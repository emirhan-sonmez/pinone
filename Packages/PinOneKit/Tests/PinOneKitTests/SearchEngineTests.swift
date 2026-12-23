import Foundation
import Testing
@testable import PinOneKit

@Suite("SearchEngine")
struct SearchEngineTests {
    @Test("Normalizer uppercases and strips separators")
    func normalization() {
        #expect(SearchNormalizer.normalize("ne 555") == "NE555")
        #expect(SearchNormalizer.normalize("AP3428KTTR-G1") == "AP3428KTTRG1")
        #expect(SearchNormalizer.normalize("ap3428/a_test.1") == "AP3428ATEST1")
    }

    @Test("Bounded Damerau-Levenshtein handles transpositions at all positions")
    func transpositionDistance() {
        #expect(SearchEngine.damerauLevenshtein("ap3248", "AP3428", maxDistance: 2) == 1)
        #expect(SearchEngine.damerauLevenshtein("pa3428", "AP3428", maxDistance: 2) == 1)
        #expect(SearchEngine.damerauLevenshtein("ap3482", "AP3428", maxDistance: 2) == 1)
        #expect(SearchEngine.damerauLevenshtein("abcdef", "xyz123", maxDistance: 2) == nil)
    }

    @Test("Ranking order follows exact > marking > prefix > suffix > typo > substring and popularity")
    func rankingPriority() {
        let entries = [
            IndexEntry(id: "sub", name: "ZZAP3428ZZ", manufacturer: "M", category: .other, summary: "Sub", popularity: 99),
            IndexEntry(id: "typo", name: "AP3498", manufacturer: "M", category: .other, summary: "Typo", popularity: 95),
            IndexEntry(id: "pref", name: "AP34280", manufacturer: "M", category: .other, summary: "Prefix", popularity: 90),
            IndexEntry(id: "mark", name: "XYZ100", manufacturer: "M", category: .other, summary: "Marking", markings: ["AP3428"], popularity: 85),
            IndexEntry(id: "exact-low", name: "AP3428", manufacturer: "M", category: .other, summary: "Exact low", popularity: 10),
            IndexEntry(id: "exact-high", name: "AP3428", manufacturer: "M", category: .other, summary: "Exact high", popularity: 80)
        ]

        let engine = SearchEngine(entries: entries)
        let results = engine.search("ap3428")

        #expect(results.map(\.entry.id) == ["exact-high", "exact-low", "mark", "pref", "typo", "sub"])
        #expect(results[0].matchKind == .exact)
        #expect(results[2].matchKind == .exactMarking)
        #expect(results[3].matchKind == .prefix)
        #expect(results[4].matchKind == .typo)
        #expect(results[5].matchKind == .substring)
    }

    @Test("Suffix stripping matches base part even when orderable is absent from aliases")
    func suffixStrippingWithoutAlias() {
        let entries = [
            IndexEntry(id: "ap3428", name: "AP3428", manufacturer: "Diodes", category: .buckConverter, summary: "Buck", popularity: 40),
            IndexEntry(id: "lm358", name: "LM358", manufacturer: "TI", category: .opamp, summary: "Dual op-amp", popularity: 90),
            IndexEntry(id: "atmega328p", name: "ATmega328P", manufacturer: "Microchip", category: .microcontroller, summary: "AVR MCU", popularity: 95),
            IndexEntry(id: "ne555", name: "NE555", manufacturer: "TI", category: .timer, summary: "Timer", popularity: 98)
        ]
        let engine = SearchEngine(entries: entries)

        let r1 = engine.search("AP3428KTTR-G1")
        #expect(r1.first?.entry.id == "ap3428")
        #expect(r1.first?.matchKind == .suffixStripped)

        let r2 = engine.search("lm358dr")
        #expect(r2.first?.entry.id == "lm358")
        #expect(r2.first?.matchKind == .suffixStripped)

        let r3 = engine.search("atmega328p-pu")
        #expect(r3.first?.entry.id == "atmega328p")
        #expect(r3.first?.matchKind == .suffixStripped)

        let r4 = engine.search("ne555p")
        #expect(r4.first?.entry.id == "ne555")
        #expect(r4.first?.matchKind == .suffixStripped)
    }

    @Test("Synthetic 20,000-entry index meets accuracy and latency budget")
    func twentyThousandEntriesPerformanceAndAccuracy() {
        let anchors: [IndexEntry] = [
            IndexEntry(
                id: "ap3428",
                name: "AP3428/A",
                manufacturer: "Diodes Incorporated",
                category: .buckConverter,
                summary: "1 A synchronous buck converter",
                aliases: ["AP3428", "AP3428A", "AP3428KTTR-G1"],
                markings: ["L2H", "BC", "L2J", "BD", "CQ"],
                packages: ["TSOT25", "U-DFN2020-6"],
                popularity: 40
            ),
            IndexEntry(
                id: "ne555",
                name: "NE555",
                manufacturer: "Texas Instruments",
                category: .timer,
                summary: "Precision timer",
                aliases: ["NE555P", "NE555D", "SE555"],
                markings: ["NE555"],
                packages: ["DIP-8", "SOIC-8"],
                popularity: 98
            ),
            IndexEntry(
                id: "lm358",
                name: "LM358",
                manufacturer: "Texas Instruments",
                category: .opamp,
                summary: "Dual operational amplifier",
                aliases: ["LM358P", "LM358N"],
                markings: ["LM358"],
                packages: ["DIP-8", "SOIC-8"],
                popularity: 95
            ),
            IndexEntry(
                id: "atmega328p",
                name: "ATmega328P",
                manufacturer: "Microchip",
                category: .microcontroller,
                summary: "8-bit AVR microcontroller",
                aliases: ["ATMEGA328P-AU"],
                markings: ["MEGA328P"],
                packages: ["DIP-28", "TQFP-32"],
                popularity: 96
            )
        ]

        let prefixes = ["TPS", "TLV", "MAX", "LTC", "AD", "INA", "MCP", "STM", "SN74", "CD40", "MP", "RT"]
        var entries = anchors
        entries.reserveCapacity(20_000)

        for i in 0..<(20_000 - anchors.count) {
            let pfx = prefixes[i % prefixes.count]
            let code = 1000 + (i / prefixes.count)
            let name = "\(pfx)\(code)"
            entries.append(
                IndexEntry(
                    id: "syn-\(i)",
                    name: name,
                    manufacturer: "Synthetic Semi",
                    category: .other,
                    summary: "Synthetic component \(i)",
                    aliases: ["\(name)DR"],
                    markings: ["M\(i % 900 + 100)"],
                    packages: ["SOIC-8"],
                    popularity: i % 50
                )
            )
        }

        let engine = SearchEngine(entries: entries)
        let checks: [(String, String)] = [
            ("ap3248", "ap3428"),
            ("AP3428KTTR-G1", "ap3428"),
            ("l2h", "ap3428"),
            ("ne 555", "ne555"),
            ("lm358dr", "lm358"),
            ("atmega328p-pu", "atmega328p")
        ]

        let clock = ContinuousClock()
        var maxDurationMs = 0.0
        for (query, expectedId) in checks {
            let results = engine.search(query)
            var elapsed = Duration.seconds(60)
            for _ in 0..<3 {
                elapsed = min(elapsed, clock.measure { _ = engine.search(query) })
            }
            let ms = Double(elapsed.components.seconds) * 1000.0
                + Double(elapsed.components.attoseconds) / 1e15
            if ms > maxDurationMs {
                maxDurationMs = ms
            }
            #expect(results.first?.entry.id == expectedId, "Query \(query) returned \(results.first?.entry.id ?? "nil")")
        }

        #expect(maxDurationMs < 80.0, "Slowest query took \(maxDurationMs) ms")
    }

    @Test("Marking and orderable queries preselect matching variant")
    func variantPreselectionForMarkingAndOrderable() async throws {
        let packageRoot = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .deletingLastPathComponent()
        let sampleDataDir = packageRoot.appendingPathComponent("App/Resources/SampleData")
        let store = BundledPartStore(directory: sampleDataDir)
        let parts = try await store.preloadAllParts()

        let ap3428 = try #require(parts["ap3428"])
        #expect(ap3428.preferredVariantId(forQuery: "l2j") == "a-tsot25")
        #expect(ap3428.preferredVariantId(forQuery: "BD") == "a-tsot25")
        #expect(ap3428.preferredVariantId(forQuery: "l2h") == "tsot25")
        #expect(ap3428.preferredVariantId(forQuery: "cq") == "udfn2020-6")
        #expect(ap3428.preferredVariantId(forQuery: "AP3428AKTTR-G1") == "a-tsot25")
        #expect(ap3428.preferredVariantId(forQuery: "ap3428dntr-g1") == "udfn2020-6")
        #expect(ap3428.preferredVariantId(forQuery: "AP3428A") == "a-tsot25")
        #expect(ap3428.preferredVariantId(forQuery: "ap3248") == nil)
        #expect(ap3428.preferredVariantId(forQuery: "ap3428") == nil)

        let atmega = try #require(parts["atmega328p"])
        #expect(atmega.preferredVariantId(forQuery: "328p") == "tqfp-32")
        #expect(atmega.preferredVariantId(forQuery: "ATMEGA328P-AU") == "tqfp-32")
        #expect(atmega.preferredVariantId(forQuery: "atmega328p-pu") == "dip-28")

        let lm317 = try #require(parts["lm317"])
        #expect(lm317.preferredVariantId(forQuery: "l3") == "sot223")
        #expect(lm317.preferredVariantId(forQuery: "LM317DCY") == "sot223")
        #expect(lm317.preferredVariantId(forQuery: "lm3") == nil)

        let lm358 = try #require(parts["lm358"])
        #expect(lm358.preferredVariantId(forQuery: "lm358dr") == "soic-8")
        #expect(lm358.preferredVariantId(forQuery: "358") == "soic-8")
        #expect(lm358.preferredVariantId(forQuery: "lm3") == nil)

        let lp5907 = try #require(parts["lp5907"])
        #expect(lp5907.preferredVariantId(forQuery: "llub") == "sot23-5")
        #expect(lp5907.preferredVariantId(forQuery: "LP5907DBVR") == "sot23-5")

        #expect(SearchMatchKind.exact.isClearLead)
        #expect(SearchMatchKind.exactMarking.isClearLead)
        #expect(SearchMatchKind.suffixStripped.isClearLead)
        #expect(!SearchMatchKind.prefix.isClearLead)
        #expect(!SearchMatchKind.typo.isClearLead)
        #expect(!SearchMatchKind.substring.isClearLead)
    }
}
