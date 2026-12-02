import Foundation
import Observation
import PinOneKit

enum DatasheetOpenMode: String, CaseIterable, Identifiable, Sendable {
    case inApp = "inApp"
    case defaultBrowser = "defaultBrowser"

    var id: String { rawValue }

    var title: String {
        switch self {
        case .inApp:
            return "In-app viewer"
        case .defaultBrowser:
            return "Default browser"
        }
    }
}

@MainActor
@Observable
final class AppModel {
    private static let recentsKey = "pinone.recents.v1"
    private static let favoritesKey = "pinone.favorites.v1"

    let store: any PartStore
    let demoConfig: DemoConfig

    private(set) var indexEntries: [IndexEntry] = []
    private(set) var entriesById: [String: IndexEntry] = [:]
    private(set) var loadedParts: [String: PartRecord] = [:]
    private(set) var searchResults: [SearchResult] = []
    private(set) var isIndexLoaded = false
    private(set) var loadError: String?

    var query: String = "" {
        didSet {
            runSearch()
        }
    }

    var recentIds: [String] = []
    var favoriteIds: [String] = []

    private var engine = SearchEngine(entries: [])
    private var inFlightTasks: [String: Task<PartRecord?, Never>] = [:]
    private var inFlightBatchIds: Set<String> = []
    private var didWriteReadyMarker = false

    init(store: (any PartStore)? = nil, demoConfig: DemoConfig = DemoConfig.parse()) {
        if let store {
            self.store = store
        } else {
            let bundledURL = Bundle.main.url(forResource: "SampleData", withExtension: nil)
                ?? Bundle.main.resourceURL
                ?? URL(fileURLWithPath: FileManager.default.currentDirectoryPath)
            self.store = BundledPartStore(directory: bundledURL)
        }
        self.demoConfig = demoConfig

        if demoConfig.isDemo {
            self.favoriteIds = ["ap3428", "lm317"]
            self.recentIds = ["ne555", "atmega328p", "stm32f103c8"]
            if let demoQuery = demoConfig.query {
                self.query = demoQuery
            }
        } else {
            self.recentIds = UserDefaults.standard.stringArray(forKey: Self.recentsKey) ?? []
            self.favoriteIds = UserDefaults.standard.stringArray(forKey: Self.favoritesKey) ?? []
        }
    }

    func loadIndexIfNeeded() async {
        guard !isIndexLoaded else { return }
        do {
            let entries = try await store.index()
            if store.isLocalBundled {
                let preloaded = try await store.preloadAllParts()
                for (id, record) in preloaded {
                    loadedParts[id] = record
                }
            }
            self.indexEntries = entries
            self.entriesById = Dictionary(uniqueKeysWithValues: entries.map { ($0.id, $0) })
            self.engine = SearchEngine(entries: entries)
            self.isIndexLoaded = true
            self.loadError = nil
            runSearch()
            if !store.isLocalBundled {
                await prefetchBatchNow(ids: initialPrefetchIds())
            }
        } catch {
            self.loadError = error.localizedDescription
        }
    }

    func loadPart(id: String) async -> PartRecord? {
        if let existing = loadedParts[id] {
            return existing
        }
        if let existingTask = inFlightTasks[id] {
            return await existingTask.value
        }
        let storeRef = store
        let task = Task<PartRecord?, Never> {
            try? await storeRef.part(id: id)
        }
        inFlightTasks[id] = task
        let record = await task.value
        inFlightTasks.removeValue(forKey: id)
        if let record {
            loadedParts[id] = record
        }
        return record
    }

    func requestPartIfNeeded(id: String) {
        guard loadedParts[id] == nil,
              inFlightTasks[id] == nil,
              !inFlightBatchIds.contains(id) else {
            return
        }
        Task {
            _ = await loadPart(id: id)
        }
    }

    func prefetchParts(ids: [String]) {
        let missing = uniqueMissingIds(ids)
        guard !missing.isEmpty else { return }
        Task {
            await prefetchBatchNow(ids: missing)
        }
    }

    func markDemoReady() {
        guard demoConfig.isDemo, !didWriteReadyMarker else { return }
        didWriteReadyMarker = true
        guard let marker = demoConfig.readyMarker else { return }
        let directory = FileManager.default.temporaryDirectory
        try? FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        let fileURL = directory.appendingPathComponent("pinone-ready-\(marker)")
        try? Data("ready\n".utf8).write(to: fileURL, options: .atomic)
    }

    func recordRecent(id: String) {
        guard !demoConfig.isDemo else { return }
        recentIds.removeAll { $0 == id }
        recentIds.insert(id, at: 0)
        if recentIds.count > 12 {
            recentIds = Array(recentIds.prefix(12))
        }
        UserDefaults.standard.set(recentIds, forKey: Self.recentsKey)
    }

    func isFavorite(id: String) -> Bool {
        favoriteIds.contains(id)
    }

    func toggleFavorite(id: String) {
        if let idx = favoriteIds.firstIndex(of: id) {
            favoriteIds.remove(at: idx)
        } else {
            favoriteIds.insert(id, at: 0)
        }
        if !demoConfig.isDemo {
            UserDefaults.standard.set(favoriteIds, forKey: Self.favoritesKey)
        }
    }

    func clearRecents() {
        recentIds.removeAll()
        if !demoConfig.isDemo {
            UserDefaults.standard.removeObject(forKey: Self.recentsKey)
        }
    }

    var favoriteEntries: [IndexEntry] {
        favoriteIds.compactMap { entriesById[$0] }
    }

    var recentEntries: [IndexEntry] {
        recentIds.compactMap { entriesById[$0] }
    }

    private func runSearch() {
        guard isIndexLoaded else {
            searchResults = []
            return
        }
        let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines)
        if trimmed.isEmpty {
            searchResults = []
            return
        }
        let hits = engine.search(trimmed, limit: 40)
        searchResults = hits
        if !store.isLocalBundled {
            let batchIds = Array(hits.prefix(10).map(\.entry.id))
            prefetchParts(ids: batchIds)
        }
    }

    private func prefetchBatchNow(ids: [String]) async {
        let missing = uniqueMissingIds(ids)
        guard !missing.isEmpty else { return }
        for id in missing {
            inFlightBatchIds.insert(id)
        }
        let batch = await store.parts(ids: missing)
        for id in missing {
            inFlightBatchIds.remove(id)
        }
        for (id, record) in batch {
            loadedParts[id] = record
        }
    }

    private func uniqueMissingIds(_ ids: [String]) -> [String] {
        var seen: Set<String> = []
        var missing: [String] = []
        missing.reserveCapacity(ids.count)
        for id in ids where seen.insert(id).inserted {
            if loadedParts[id] == nil && inFlightTasks[id] == nil && !inFlightBatchIds.contains(id) {
                missing.append(id)
            }
        }
        return missing
    }

    private func initialPrefetchIds() -> [String] {
        var seen: Set<String> = []
        var ids: [String] = []

        func append(_ id: String) {
            guard ids.count < 10, seen.insert(id).inserted else { return }
            ids.append(id)
        }

        if let demoPart = demoConfig.partId {
            append(demoPart)
        }
        for hit in searchResults.prefix(10) {
            append(hit.entry.id)
        }
        for id in favoriteIds.prefix(10) {
            append(id)
        }
        for id in recentIds.prefix(10) {
            append(id)
        }
        for entry in indexEntries.prefix(10) {
            append(entry.id)
        }
        return ids
    }
}
