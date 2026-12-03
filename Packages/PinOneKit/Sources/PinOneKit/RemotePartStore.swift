import Foundation
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif

public struct HTTPRequest: Sendable, Equatable {
    public var method: String
    public var url: URL
    public var headers: [String: String]
    public var body: Data?

    public init(method: String, url: URL, headers: [String: String] = [:], body: Data? = nil) {
        self.method = method
        self.url = url
        self.headers = headers
        self.body = body
    }
}

public struct HTTPResponse: Sendable {
    public var status: Int
    public var headers: [String: String]
    public var body: Data

    public init(status: Int, headers: [String: String] = [:], body: Data = Data()) {
        self.status = status
        self.headers = headers
        self.body = body
    }

    func header(_ name: String) -> String? {
        headers.first { $0.key.caseInsensitiveCompare(name) == .orderedSame }?.value
    }
}

public protocol HTTPTransport: Sendable {
    func send(_ request: HTTPRequest) async throws -> HTTPResponse
}

public struct URLSessionTransport: HTTPTransport {
    private let session: URLSession

    public init(timeout: TimeInterval = 10) {
        let config = URLSessionConfiguration.ephemeral
        config.timeoutIntervalForRequest = timeout
        config.requestCachePolicy = .reloadIgnoringLocalCacheData
        config.urlCache = nil
        self.session = URLSession(configuration: config)
    }

    public func send(_ request: HTTPRequest) async throws -> HTTPResponse {
        var urlRequest = URLRequest(url: request.url)
        urlRequest.httpMethod = request.method
        urlRequest.httpBody = request.body
        for (key, value) in request.headers {
            urlRequest.setValue(value, forHTTPHeaderField: key)
        }
        let (data, response) = try await session.data(for: urlRequest)
        guard let http = response as? HTTPURLResponse else {
            throw RemotePartStoreError.badResponse(0)
        }
        var headers: [String: String] = [:]
        for (key, value) in http.allHeaderFields {
            if let key = key as? String, let value = value as? String {
                headers[key] = value
            }
        }
        return HTTPResponse(status: http.statusCode, headers: headers, body: data)
    }
}

public enum RemotePartStoreError: Error, Sendable, Equatable {
    case badResponse(Int)
    case rateLimited
}

public struct RemoteDataStatus: Sendable, Equatable {
    public let version: String?
    public let indexCount: Int
    public let cachedParts: Int
}

public actor RemotePartStore: PartStore {
    public static let deviceHeader = "X-PinOne-Device"
    public static let maxBatch = 20

    private let baseURL: URL
    private let deviceId: String
    private let transport: any HTTPTransport
    private let fallback: (any PartStore)?
    private let cache: PartDiskCache
    private let decoder = JSONDecoder()
    private var entries: [IndexEntry]?
    private var revs: [String: String] = [:]
    private var memory: [String: PartRecord] = [:]

    public init(
        baseURL: URL,
        cacheDirectory: URL,
        deviceId: String,
        transport: any HTTPTransport = URLSessionTransport(),
        fallback: (any PartStore)? = nil
    ) {
        self.baseURL = baseURL
        self.deviceId = deviceId
        self.transport = transport
        self.fallback = fallback
        self.cache = PartDiskCache(directory: cacheDirectory)
    }

    public func index() async throws -> [IndexEntry] {
        if let entries {
            return entries
        }
        if let cached = cache.loadIndex(), let decoded = try? decoder.decode([IndexEntry].self, from: cached) {
            adopt(decoded)
            return decoded
        }
        do {
            if let fresh = try await fetchIndex(etag: nil) {
                return fresh
            }
        } catch {
            if let fallback {
                let entries = try await fallback.index()
                self.entries = entries
                return entries
            }
            throw error
        }
        throw RemotePartStoreError.badResponse(304)
    }

    public func refreshIndex() async -> [IndexEntry]? {
        try? await fetchIndex(etag: cache.loadETag())
    }

    public func part(id: String) async throws -> PartRecord {
        guard PartDiskCache.isValidIdentifier(id) else {
            throw PartStoreError.invalidPartIdentifier(id)
        }
        if let record = memory[id] ?? loadFromDisk(id: id) {
            return record
        }
        do {
            let response = try await transport.send(request("GET", path: "v1/parts/\(id)"))
            switch response.status {
            case 200:
                let record = try decodePart(response.body, id: id)
                store(record, raw: response.body)
                return record
            case 404:
                throw PartStoreError.partNotFound(id)
            case 429:
                throw RemotePartStoreError.rateLimited
            default:
                throw RemotePartStoreError.badResponse(response.status)
            }
        } catch {
            if let fallback, let record = try? await fallback.part(id: id) {
                return record
            }
            throw error
        }
    }

    public func parts(ids: [String]) async -> [String: PartRecord] {
        var result: [String: PartRecord] = [:]
        var missing: [String] = []
        var seen: Set<String> = []
        for id in ids where seen.insert(id).inserted && PartDiskCache.isValidIdentifier(id) {
            if let record = memory[id] ?? loadFromDisk(id: id) {
                result[id] = record
            } else {
                missing.append(id)
            }
        }
        var start = 0
        while start < missing.count {
            let chunk = Array(missing[start..<min(start + Self.maxBatch, missing.count)])
            start += Self.maxBatch
            for (id, record) in await fetchBatch(chunk) {
                result[id] = record
            }
        }
        if let fallback {
            let unresolved = missing.filter { result[$0] == nil }
            if !unresolved.isEmpty {
                for (id, record) in await fallback.parts(ids: unresolved) {
                    result[id] = record
                }
            }
        }
        return result
    }

    public func preloadAllParts() async throws -> [String: PartRecord] {
        for id in cache.cachedIds() where memory[id] == nil {
            _ = loadFromDisk(id: id)
        }
        return memory
    }

    public func dataStatus() async -> RemoteDataStatus? {
        status()
    }

    public func status() -> RemoteDataStatus {
        RemoteDataStatus(version: cache.loadETag(), indexCount: entries?.count ?? 0, cachedParts: cache.cachedIds().count)
    }

    private func adopt(_ decoded: [IndexEntry]) {
        entries = decoded
        var map: [String: String] = [:]
        for entry in decoded {
            if let rev = entry.rev {
                map[entry.id] = rev
            }
        }
        guard !map.isEmpty else { return }
        revs = map
        memory = memory.filter { map[$0.key] != nil && cache.rev(of: $0.key) == map[$0.key] }
        cache.prune(keeping: map)
    }

    private func fetchIndex(etag: String?) async throws -> [IndexEntry]? {
        var req = request("GET", path: "v1/index")
        if let etag {
            req.headers["If-None-Match"] = "\"\(etag)\""
        }
        let response = try await transport.send(req)
        if response.status == 304 {
            return nil
        }
        guard response.status == 200 else {
            throw response.status == 429 ? RemotePartStoreError.rateLimited : RemotePartStoreError.badResponse(response.status)
        }
        let decoded: [IndexEntry]
        do {
            decoded = try decoder.decode([IndexEntry].self, from: response.body)
        } catch {
            throw PartStoreError.decodingFailed("index: \(error.localizedDescription)")
        }
        let version = response.header("ETag")?.trimmingCharacters(in: CharacterSet(charactersIn: "\"W/ "))
        cache.saveIndex(response.body, etag: version)
        adopt(decoded)
        return decoded
    }

    private func fetchBatch(_ ids: [String]) async -> [String: PartRecord] {
        guard let body = try? JSONSerialization.data(withJSONObject: ["ids": ids]) else { return [:] }
        var req = request("POST", path: "v1/parts")
        req.headers["Content-Type"] = "application/json"
        req.body = body
        guard let response = try? await transport.send(req), response.status == 200,
              let object = try? JSONSerialization.jsonObject(with: response.body) as? [String: Any],
              let parts = object["parts"] as? [String: Any] else {
            return [:]
        }
        var result: [String: PartRecord] = [:]
        for id in ids {
            guard let value = parts[id],
                  let raw = try? JSONSerialization.data(withJSONObject: value),
                  let record = try? decodePart(raw, id: id) else { continue }
            store(record, raw: raw)
            result[id] = record
        }
        return result
    }

    private func decodePart(_ data: Data, id: String) throws -> PartRecord {
        let record: PartRecord
        do {
            record = try decoder.decode(PartRecord.self, from: data)
        } catch {
            throw PartStoreError.decodingFailed("\(id): \(error.localizedDescription)")
        }
        guard record.id == id else {
            throw PartStoreError.decodingFailed("\(id): id mismatch")
        }
        return record
    }

    private func store(_ record: PartRecord, raw: Data) {
        memory[record.id] = record
        cache.savePart(id: record.id, data: raw, rev: revs[record.id])
    }

    private func loadFromDisk(id: String) -> PartRecord? {
        if let expected = revs[id], cache.rev(of: id) != expected {
            return nil
        }
        guard let data = cache.loadPart(id: id), let record = try? decodePart(data, id: id) else {
            return nil
        }
        memory[id] = record
        return record
    }

    private func request(_ method: String, path: String) -> HTTPRequest {
        HTTPRequest(
            method: method,
            url: baseURL.appendingPathComponent(path),
            headers: [Self.deviceHeader: deviceId, "Accept": "application/json"]
        )
    }
}
