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

enum PartLoadResult: Sendable {
    case loaded(PartRecord)
    case notFound
    case failed(String)
}

@MainActor
@Observable
final class AppModel {
    private static let recentsKey = "pinone.recents.v1"
    private static let favoritesKey = "pinone.favorites.v1"
    private static let deviceKey = "pinone.device.v1"

    let store: any PartStore
    let demoConfig: DemoConfig

    private(set) var indexEntries: [IndexEntry] = []
    private(set) var entriesById: [String: IndexEntry] = [:]
    private(set) var loadedParts: [String: PartRecord] = [:]
    private(set) var searchResults: [SearchResult] = []
    private(set) var isIndexLoaded = false
    private(set) var loadError: String?
    private(set) var dataStatus: RemoteDataStatus?

    var query: String = "" {
        didSet {
            runSearch()
        }
    }

    var recentIds: [String] = []
    var favoriteIds: [String] = []

    private var engine = SearchEngine(entries: [])
    private var inFlightTasks: [String: Task<PartLoadResult, Never>] = [:]
    private var inFlightBatchIds: Set<String> = []
    private var didWriteReadyMarker = false

    init(store: (any PartStore)? = nil, demoConfig: DemoConfig = DemoConfig.parse()) {
        if let store {
            self.store = store
        } else {
            self.store = Self.makeDefaultStore(demo: demoConfig.isDemo)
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

    private static func makeDefaultStore(demo: Bool) -> any PartStore {
        let bundledURL = Bundle.main.url(forResource: "SampleData", withExtension: nil)
            ?? Bundle.main.resourceURL
            ?? URL(fileURLWithPath: FileManager.default.currentDirectoryPath)
        let bundled = BundledPartStore(directory: bundledURL)
        guard !demo,
              let raw = Bundle.main.object(forInfoDictionaryKey: "PinOneAPIBaseURL") as? String,
              let baseURL = URL(string: raw), baseURL.scheme == "https",
              let caches = FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask).first else {
            return bundled
        }
        return RemotePartStore(
            baseURL: baseURL,
            cacheDirectory: caches.appendingPathComponent("pinone-data", isDirectory: true),
            deviceId: deviceId(),
            fallback: bundled
        )
    }

    private static func deviceId() -> String {
        if let existing = UserDefaults.standard.string(forKey: deviceKey), UUID(uuidString: existing) != nil {
            return existing
        }
        let fresh = UUID().uuidString.lowercased()
        UserDefaults.standard.set(fresh, forKey: deviceKey)
        return fresh
    }

    func loadIndexIfNeeded() async {
        guard !isIndexLoaded else { return }
        do {
            var entries = try await store.index()
            var preloaded = try await store.preloadAllParts()
            if demoConfig.isDemo, let extraMarking = demoConfig.demoMarking, !extraMarking.isEmpty {
                applyDemoMarkingOverride(extraMarking, entries: &entries, parts: &preloaded)
            }
            for (id, record) in preloaded {
                loadedParts[id] = record
            }
            applyIndex(entries)
            self.isIndexLoaded = true
            self.loadError = nil
            runSearch()
            if !store.isLocalBundled {
                await prefetchBatchNow(ids: initialPrefetchIds())
                await refreshRemoteIndex()
            }
        } catch {
            self.loadError = error.localizedDescription
        }
    }

    func refreshRemoteIndex() async {
        if let fresh = await store.refreshIndex() {
            let revs = Dictionary(uniqueKeysWithValues: fresh.compactMap { entry in entry.rev.map { (entry.id, $0) } })
            loadedParts = loadedParts.filter { id, _ in
                guard let newRev = revs[id] else { return false }
                return entriesById[id]?.rev == newRev
            }
            applyIndex(fresh)
            runSearch()
        }
        dataStatus = await store.dataStatus()
    }

    private func applyIndex(_ entries: [IndexEntry]) {
        indexEntries = entries
        entriesById = Dictionary(entries.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
        engine = SearchEngine(entries: entries)
    }

    func loadPartResult(id: String) async -> PartLoadResult {
        if let existing = loadedParts[id] {
            return .loaded(existing)
        }
        if let existingTask = inFlightTasks[id] {
            return await existingTask.value
        }
        let storeRef = store
        let task = Task<PartLoadResult, Never> {
            do {
                let record = try await storeRef.part(id: id)
                return .loaded(record)
            } catch PartStoreError.partNotFound, PartStoreError.invalidPartIdentifier {
                return .notFound
            } catch {
                return .failed(error.localizedDescription)
            }
        }
        inFlightTasks[id] = task
        let result = await task.value
        inFlightTasks.removeValue(forKey: id)
        if case .loaded(let record) = result {
            loadedParts[id] = record
        }
        return result
    }

    func loadPart(id: String) async -> PartRecord? {
        if case .loaded(let record) = await loadPartResult(id: id) {
            return record
        }
        return nil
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

    var markingMatchGroup: MarkingMatchGroup? {
        guard isIndexLoaded else { return nil }
        return MarkingMatcher.candidates(for: query, in: indexEntries, loadedParts: loadedParts)
    }

    var currentDataVersion: String {
        dataStatus?.version ?? (store.isLocalBundled ? "bundled" : "offline")
    }

    func effectiveDatasheetPage(for variant: PartVariant) -> Int? {
        if demoConfig.isDemo, let overridePage = demoConfig.datasheetPage, overridePage >= 1 {
            return overridePage
        }
        return variant.page
    }

    private func applyDemoMarkingOverride(
        _ marking: String,
        entries: inout [IndexEntry],
        parts: inout [String: PartRecord]
    ) {
        let targets: [(partId: String, variantId: String)] = [
            ("lp5907", "sot23-5"),
            ("lm317", "sot223")
        ]

        for target in targets {
            if let idx = entries.firstIndex(where: { $0.id == target.partId }) {
                let existing = entries[idx]
                if !existing.markings.contains(where: { $0.caseInsensitiveCompare(marking) == .orderedSame }) {
                    entries[idx] = IndexEntry(
                        id: existing.id,
                        name: existing.name,
                        manufacturer: existing.manufacturer,
                        category: existing.category,
                        summary: existing.summary,
                        aliases: existing.aliases,
                        markings: existing.markings + [marking],
                        packages: existing.packages,
                        popularity: existing.popularity,
                        status: existing.status,
                        rev: existing.rev
                    )
                }
            }

            if let record = parts[target.partId] {
                let updatedVariants = record.variants.map { variant -> PartVariant in
                    guard variant.id == target.variantId else { return variant }
                    let current = variant.marking ?? []
                    if current.contains(where: { $0.caseInsensitiveCompare(marking) == .orderedSame }) {
                        return variant
                    }
                    return PartVariant(
                        id: variant.id,
                        label: variant.label,
                        orderable: variant.orderable,
                        marking: current + [marking],
                        note: variant.note,
                        page: variant.page,
                        package: variant.package,
                        pins: variant.pins
                    )
                }
                parts[target.partId] = PartRecord(
                    schema: record.schema,
                    id: record.id,
                    name: record.name,
                    manufacturer: record.manufacturer,
                    category: record.category,
                    summary: record.summary,
                    aliases: record.aliases,
                    popularity: record.popularity,
                    datasheet: record.datasheet,
                    pins: record.pins,
                    variants: updatedVariants,
                    specs: record.specs,
                    calculators: record.calculators,
                    provenance: record.provenance
                )
            }
        }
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
