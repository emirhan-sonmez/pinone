import Foundation
import Testing
@testable import PinOneKit

@Suite("Full dataset (local only)")
struct FullDatasetTests {
    static var dataDirectory: URL? {
        guard let path = ProcessInfo.processInfo.environment["PINONE_DATA_DIR"], !path.isEmpty else { return nil }
        return URL(fileURLWithPath: path)
    }

    @Test("Every part record and the index decode and lay out", .enabled(if: dataDirectory != nil))
    func decodesEverything() async throws {
        let store = BundledPartStore(directory: try #require(Self.dataDirectory))
        let entries = try await store.index()
        #expect(!entries.isEmpty)
        var failures: [String] = []
        for entry in entries {
            do {
                let part = try await store.part(id: entry.id)
                for variant in part.variants {
                    let geometry = PinLayout.layout(for: variant)
                    if geometry.pins.count != variant.pins.count { failures.append("\(entry.id)/\(variant.id): \(geometry.pins.count) of \(variant.pins.count) pins placed") }
                }
            } catch {
                failures.append("\(entry.id): \(error)")
            }
        }
        #expect(failures.isEmpty, "\(failures.joined(separator: "\n"))")
    }
}

@Suite("Live API (local only)")
struct LiveAPITests {
    static var apiURL: URL? {
        guard let value = ProcessInfo.processInfo.environment["PINONE_API_URL"], !value.isEmpty else { return nil }
        return URL(string: value)
    }

    @Test("Index and a batch come back over real HTTP", .enabled(if: apiURL != nil))
    func liveRoundTrip() async throws {
        let dir = FileManager.default.temporaryDirectory.appendingPathComponent("pinone-live-\(UUID().uuidString)")
        let store = RemotePartStore(baseURL: try #require(Self.apiURL), cacheDirectory: dir, deviceId: UUID().uuidString)
        let entries = try await store.index()
        #expect(entries.count > 100)
        let ids = Array(entries.prefix(25).map(\.id))
        let parts = await store.parts(ids: ids)
        #expect(parts.count == 25)
        #expect(await store.refreshIndex() == nil)
        #expect(await store.status().cachedParts == 25)
    }
}
