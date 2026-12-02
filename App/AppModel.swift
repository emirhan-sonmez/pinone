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
    private var inFlightLoads: Set<String> = []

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
            self.indexEntries = entries
            self.entriesById = Dictionary(uniqueKeysWithValues: entries.map { ($0.id, $0) })
            self.engine = SearchEngine(entries: entries)
            self.isIndexLoaded = true
            self.loadError = nil
            runSearch()
            await preloadInitialThumbnails()
        } catch {
            self.loadError = error.localizedDescription
        }
    }

    func loadPart(id: String) async -> PartRecord? {
        if let existing = loadedParts[id] {
            return existing
        }
        if inFlightLoads.contains(id) {
            return loadedParts[id]
        }
        inFlightLoads.insert(id)
        defer { inFlightLoads.remove(id) }
        do {
            let record = try await store.part(id: id)
            loadedParts[id] = record
            return record
        } catch {
            return nil
        }
    }

    func requestThumbnailLoad(id: String) {
        guard loadedParts[id] == nil, !inFlightLoads.contains(id) else { return }
        Task {
            _ = await loadPart(id: id)
        }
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
        let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines)
        if trimmed.isEmpty {
            searchResults = []
            return
        }
        let hits = engine.search(trimmed, limit: 40)
        searchResults = hits
        for hit in hits.prefix(8) {
            requestThumbnailLoad(id: hit.entry.id)
        }
    }

    private func preloadInitialThumbnails() async {
        var idsToLoad: [String] = []
        if let demoPart = demoConfig.partId {
            idsToLoad.append(demoPart)
        }
        idsToLoad.append(contentsOf: searchResults.prefix(8).map(\.entry.id))
        idsToLoad.append(contentsOf: favoriteIds.prefix(6))
        idsToLoad.append(contentsOf: recentIds.prefix(6))
        idsToLoad.append(contentsOf: indexEntries.prefix(10).map(\.id))

        var seen: Set<String> = []
        for id in idsToLoad where seen.insert(id).inserted {
            _ = await loadPart(id: id)
        }
    }
}
