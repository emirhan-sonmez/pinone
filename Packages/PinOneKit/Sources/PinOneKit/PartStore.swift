import Foundation

public enum PartStoreError: Error, Sendable, Equatable {
    case indexNotFound(URL)
    case partNotFound(String)
    case invalidPartIdentifier(String)
    case decodingFailed(String)
}

public protocol PartStore: Sendable {
    var isLocalBundled: Bool { get }
    func index() async throws -> [IndexEntry]
    func part(id: String) async throws -> PartRecord
    func parts(ids: [String]) async -> [String: PartRecord]
    func preloadAllParts() async throws -> [String: PartRecord]
    func refreshIndex() async -> [IndexEntry]?
    func dataStatus() async -> RemoteDataStatus?
}

public extension PartStore {
    var isLocalBundled: Bool { false }

    func parts(ids: [String]) async -> [String: PartRecord] {
        var result: [String: PartRecord] = [:]
        var seen: Set<String> = []
        for id in ids where seen.insert(id).inserted {
            if let record = try? await part(id: id) {
                result[id] = record
            }
        }
        return result
    }

    func preloadAllParts() async throws -> [String: PartRecord] {
        [:]
    }

    func refreshIndex() async -> [IndexEntry]? {
        nil
    }

    func dataStatus() async -> RemoteDataStatus? {
        nil
    }
}

public actor BundledPartStore: PartStore {
    public nonisolated var isLocalBundled: Bool { true }
    private let rootDirectory: URL
    private let decoder: JSONDecoder
    private var cachedIndex: [IndexEntry]?
    private var cachedParts: [String: PartRecord]

    public init(directory: URL) {
        let directIndex = directory.appendingPathComponent("index.json")
        let nestedSampleData = directory.appendingPathComponent("SampleData", isDirectory: true)
        let nestedIndex = nestedSampleData.appendingPathComponent("index.json")
        if FileManager.default.fileExists(atPath: directIndex.path) {
            self.rootDirectory = directory
        } else if FileManager.default.fileExists(atPath: nestedIndex.path) {
            self.rootDirectory = nestedSampleData
        } else {
            self.rootDirectory = directory
        }
        self.decoder = JSONDecoder()
        self.cachedIndex = nil
        self.cachedParts = [:]
    }

    public func index() async throws -> [IndexEntry] {
        if let cachedIndex {
            return cachedIndex
        }
        let url = rootDirectory.appendingPathComponent("index.json")
        guard FileManager.default.fileExists(atPath: url.path) else {
            throw PartStoreError.indexNotFound(url)
        }
        let data = try Data(contentsOf: url)
        do {
            let decoded = try decoder.decode([IndexEntry].self, from: data)
            cachedIndex = decoded
            return decoded
        } catch {
            throw PartStoreError.decodingFailed("index.json: \(error.localizedDescription)")
        }
    }

    public func part(id: String) async throws -> PartRecord {
        guard isValidPartIdentifier(id) else {
            throw PartStoreError.invalidPartIdentifier(id)
        }
        if let cached = cachedParts[id] {
            return cached
        }
        let url = rootDirectory
            .appendingPathComponent("parts", isDirectory: true)
            .appendingPathComponent("\(id).json")
        guard FileManager.default.fileExists(atPath: url.path) else {
            throw PartStoreError.partNotFound(id)
        }
        let data = try Data(contentsOf: url)
        do {
            let decoded = try decoder.decode(PartRecord.self, from: data)
            cachedParts[id] = decoded
            return decoded
        } catch {
            throw PartStoreError.decodingFailed("\(id).json: \(error.localizedDescription)")
        }
    }

    public func parts(ids: [String]) async -> [String: PartRecord] {
        var result: [String: PartRecord] = [:]
        result.reserveCapacity(ids.count)
        var seen: Set<String> = []
        for id in ids where seen.insert(id).inserted {
            if let record = try? await part(id: id) {
                result[id] = record
            }
        }
        return result
    }

    public func preloadAllParts() async throws -> [String: PartRecord] {
        let entries = try await index()
        for entry in entries where cachedParts[entry.id] == nil {
            _ = try await part(id: entry.id)
        }
        return cachedParts
    }

    public func clearCache() {
        cachedIndex = nil
        cachedParts.removeAll()
    }

    private func isValidPartIdentifier(_ id: String) -> Bool {
        guard !id.isEmpty, id.count <= 64 else { return false }
        for scalar in id.unicodeScalars {
            let value = scalar.value
            let isLower = value >= 97 && value <= 122
            let isDigit = value >= 48 && value <= 57
            let isDash = value == 45
            if !(isLower || isDigit || isDash) {
                return false
            }
        }
        return id.first != "-"
    }
}
