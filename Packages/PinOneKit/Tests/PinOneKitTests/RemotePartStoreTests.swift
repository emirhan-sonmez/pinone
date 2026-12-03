import Foundation
import Testing
@testable import PinOneKit

final class MockTransport: HTTPTransport, @unchecked Sendable {
    private let lock = NSLock()
    private var parts: [String: String]
    private var revs: [String: String]
    private(set) var requests: [HTTPRequest] = []
    var failAll = false
    var version = "v1"

    init(parts: [String: String], revs: [String: String]) {
        self.parts = parts
        self.revs = revs
    }

    func update(id: String, json: String, rev: String, version: String) {
        lock.lock()
        parts[id] = json
        revs[id] = rev
        self.version = version
        lock.unlock()
    }

    var log: [HTTPRequest] {
        lock.lock()
        defer { lock.unlock() }
        return requests
    }

    func send(_ request: HTTPRequest) async throws -> HTTPResponse {
        let (parts, revs, version, fail) = lock.withLock {
            requests.append(request)
            return (self.parts, self.revs, self.version, failAll)
        }
        if fail {
            throw URLError(.notConnectedToInternet)
        }
        guard request.headers[RemotePartStore.deviceHeader] == "dev-1" else {
            return HTTPResponse(status: 401)
        }
        let path = request.url.path
        if path.hasSuffix("/v1/index") {
            if request.headers["If-None-Match"] == "\"\(version)\"" {
                return HTTPResponse(status: 304)
            }
            let entries = parts.keys.sorted().map { id in
                "{\"id\":\"\(id)\",\"name\":\"\(id.uppercased())\",\"manufacturer\":\"X\",\"category\":\"future-thing\",\"summary\":\"s\",\"aliases\":[],\"markings\":[],\"packages\":[],\"popularity\":1,\"rev\":\"\(revs[id] ?? "")\"}"
            }
            return HTTPResponse(status: 200, headers: ["Etag": "\"\(version)\""], body: Data("[\(entries.joined(separator: ","))]".utf8))
        }
        if request.method == "POST", path.hasSuffix("/v1/parts") {
            let body = try JSONSerialization.jsonObject(with: request.body ?? Data()) as? [String: [String]]
            let ids = body?["ids"] ?? []
            let found = ids.filter { parts[$0] != nil }.map { "\"\($0)\":\(parts[$0]!)" }
            return HTTPResponse(status: 200, body: Data("{\"version\":\"\(version)\",\"parts\":{\(found.joined(separator: ","))},\"missing\":[]}".utf8))
        }
        if let range = path.range(of: "/v1/parts/") {
            let id = String(path[range.upperBound...])
            guard let json = parts[id] else { return HTTPResponse(status: 404) }
            return HTTPResponse(status: 200, body: Data(json.utf8))
        }
        return HTTPResponse(status: 404)
    }
}

func partJSON(_ id: String, summary: String = "s") -> String {
    """
    {"schema":1,"id":"\(id)","name":"\(id.uppercased())","manufacturer":"X","category":"timer","summary":"\(summary)","aliases":[],"popularity":1,"datasheet":{"url":"https://example.com/\(id).pdf"},"pins":{"VCC":{"type":"power","desc":"Supply"},"GND":{"type":"ground","desc":"Ground"}},"variants":[{"id":"dip","label":"DIP-2","package":{"family":"dual","name":"DIP-2","count":2},"pins":[{"n":"1","name":"GND"},{"n":"2","name":"VCC"}]}],"specs":[],"provenance":{"status":"ai","extractor":"test","extracted_at":"2026-12-03","checks":[]}}
    """
}

@Suite("RemotePartStore")
struct RemotePartStoreTests {
    let base = URL(string: "https://pinone.example.com")!

    func tempDir() -> URL {
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("pinone-test-\(UUID().uuidString)")
        try? FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
        return url
    }

    func makeTransport() -> MockTransport {
        MockTransport(parts: ["ne555": partJSON("ne555"), "lm317": partJSON("lm317"), "ap3428": partJSON("ap3428")],
                      revs: ["ne555": "r1", "lm317": "r1", "ap3428": "r1"])
    }

    @Test("Index decodes unknown categories as other and is cached on disk")
    func indexCaching() async throws {
        let dir = tempDir()
        let transport = makeTransport()
        let store = RemotePartStore(baseURL: base, cacheDirectory: dir, deviceId: "dev-1", transport: transport)
        let entries = try await store.index()
        #expect(entries.count == 3)
        #expect(entries.allSatisfy { $0.category == .other })
        #expect(entries.first?.rev == "r1")

        transport.failAll = true
        let offline = RemotePartStore(baseURL: base, cacheDirectory: dir, deviceId: "dev-1", transport: transport)
        #expect(try await offline.index().count == 3)
        #expect(await offline.status().version == "v1")
    }

    @Test("Batch fetch chunks by 20 and serves later reads from disk")
    func batchAndDisk() async throws {
        let dir = tempDir()
        var parts: [String: String] = [:]
        var revs: [String: String] = [:]
        for i in 0..<45 {
            parts["p\(i)"] = partJSON("p\(i)")
            revs["p\(i)"] = "r"
        }
        let transport = MockTransport(parts: parts, revs: revs)
        let store = RemotePartStore(baseURL: base, cacheDirectory: dir, deviceId: "dev-1", transport: transport)
        _ = try await store.index()
        let fetched = await store.parts(ids: parts.keys.sorted() + ["p0", "nope"])
        #expect(fetched.count == 45)
        #expect(transport.log.filter { $0.method == "POST" }.count == 3)

        transport.failAll = true
        let reopened = RemotePartStore(baseURL: base, cacheDirectory: dir, deviceId: "dev-1", transport: transport)
        _ = try await reopened.index()
        let preloaded = try await reopened.preloadAllParts()
        #expect(preloaded.count == 45)
        #expect(try await reopened.part(id: "p7").id == "p7")
    }

    @Test("Changed rev on index refresh drops the stale cached part")
    func revInvalidation() async throws {
        let dir = tempDir()
        let transport = makeTransport()
        let store = RemotePartStore(baseURL: base, cacheDirectory: dir, deviceId: "dev-1", transport: transport)
        _ = try await store.index()
        #expect(try await store.part(id: "ne555").summary == "s")
        #expect(await store.refreshIndex() == nil)

        transport.update(id: "ne555", json: partJSON("ne555", summary: "fixed"), rev: "r2", version: "v2")
        let refreshed = await store.refreshIndex()
        #expect(refreshed?.first { $0.id == "ne555" }?.rev == "r2")
        #expect(try await store.part(id: "ne555").summary == "fixed")
        #expect(try await store.part(id: "lm317").summary == "s")
    }

    @Test("Falls back to the bundled store when offline with no cache")
    func offlineFallback() async throws {
        let transport = makeTransport()
        transport.failAll = true
        let fallback = MemoryStore(records: ["ne555": try JSONDecoder().decode(PartRecord.self, from: Data(partJSON("ne555").utf8))])
        let store = RemotePartStore(baseURL: base, cacheDirectory: tempDir(), deviceId: "dev-1", transport: transport, fallback: fallback)
        #expect(try await store.index().map(\.id) == ["ne555"])
        #expect(try await store.part(id: "ne555").id == "ne555")
        await #expect(throws: (any Error).self) { try await store.part(id: "lm317") }
        await #expect(throws: PartStoreError.invalidPartIdentifier("../x")) { try await store.part(id: "../x") }
    }

    @Test("Rejects a record whose id does not match the request")
    func idMismatch() async throws {
        let transport = MockTransport(parts: ["ne555": partJSON("lm317")], revs: ["ne555": "r"])
        let store = RemotePartStore(baseURL: base, cacheDirectory: tempDir(), deviceId: "dev-1", transport: transport)
        await #expect(throws: (any Error).self) { try await store.part(id: "ne555") }
    }
}

actor MemoryStore: PartStore {
    let records: [String: PartRecord]

    init(records: [String: PartRecord]) {
        self.records = records
    }

    func index() async throws -> [IndexEntry] {
        records.values.map { IndexEntry(id: $0.id, name: $0.name, manufacturer: $0.manufacturer, category: $0.category, summary: $0.summary) }
    }

    func part(id: String) async throws -> PartRecord {
        guard let record = records[id] else { throw PartStoreError.partNotFound(id) }
        return record
    }
}
