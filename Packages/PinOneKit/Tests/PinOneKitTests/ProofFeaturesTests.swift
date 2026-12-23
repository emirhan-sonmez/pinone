import Foundation
import Testing
@testable import PinOneKit

@Suite("Pin One 0.4 features")
struct ProofFeaturesTests {
    @Test("Variant page decodes leniently for valid, missing, null, wrong type, and below 1")
    func variantPageLenientDecoding() throws {
        func decodeVariant(pageField: String?) throws -> PartVariant {
            let pagePart = pageField.map { ",\"page\":\($0)" } ?? ""
            let raw = """
            {"id":"v1","label":"V1"\(pagePart),"package":{"family":"sot","name":"SOT-23-5","count":5},"pins":[{"n":"1","name":"IN"}]}
            """
            return try JSONDecoder().decode(PartVariant.self, from: Data(raw.utf8))
        }

        #expect(try decodeVariant(pageField: "5").page == 5)
        #expect(try decodeVariant(pageField: "1").page == 1)
        #expect(try decodeVariant(pageField: "0").page == nil)
        #expect(try decodeVariant(pageField: "-3").page == nil)
        #expect(try decodeVariant(pageField: "null").page == nil)
        #expect(try decodeVariant(pageField: nil).page == nil)
        #expect(try decodeVariant(pageField: #""5""#).page == nil)
        #expect(try decodeVariant(pageField: "5.5").page == nil)
        #expect(try decodeVariant(pageField: "true").page == nil)
        #expect(try decodeVariant(pageField: "[]").page == nil)
        #expect(try decodeVariant(pageField: "{}").page == nil)

        let constructedZero = PartVariant(
            id: "v0",
            label: "V0",
            page: 0,
            package: PackageSpec(family: .sot, name: "SOT-23-5", count: 5),
            pins: [VariantPin(n: "1", name: "IN")]
        )
        #expect(constructedZero.page == nil)

        let constructedValid = PartVariant(
            id: "v2",
            label: "V2",
            page: 7,
            package: PackageSpec(family: .sot, name: "SOT-23-5", count: 5),
            pins: [VariantPin(n: "1", name: "IN")]
        )
        let encoded = try JSONEncoder().encode(constructedValid)
        let roundTripped = try JSONDecoder().decode(PartVariant.self, from: encoded)
        #expect(roundTripped.page == 7)
    }

    @Test("VariantComparator compares same pin count variants and ignores different counts when a same-count variant exists")
    func variantComparisonSameCount() throws {
        let packageRoot = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .deletingLastPathComponent()
        let ap3428Data = try Data(contentsOf: packageRoot.appendingPathComponent("App/Resources/SampleData/parts/ap3428.json"))
        let ap3428 = try JSONDecoder().decode(PartRecord.self, from: ap3428Data)

        let tsot25Comps = VariantComparator.compare(selectedVariantId: "tsot25", in: ap3428)
        #expect(tsot25Comps.count == 1)
        let comp = try #require(tsot25Comps.first)
        #expect(comp.otherVariantId == "a-tsot25")
        #expect(comp.samePinCount)
        #expect(comp.differences.map(\.pinName) == ["EN", "LX", "VIN", "FB"])
        #expect(comp.differences[0] == PinNumberDifference(pinName: "EN", selectedPinNumber: "1", otherPinNumber: "3"))
        #expect(comp.differences[2] == PinNumberDifference(pinName: "VIN", selectedPinNumber: "4", otherPinNumber: "1"))

        let summary = VariantComparator.warningSummary(for: comp)
        #expect(summary == "Pin order differs from AP3428A TSOT25: EN is pin 1 here, pin 3 there; LX is pin 3 here, pin 5 there")

        let aTsot25 = try #require(ap3428.variants.first(where: { $0.id == "a-tsot25" }))
        #expect(VariantComparator.noteDescribesPinOrderDifference(aTsot25.note))
        #expect(!VariantComparator.noteDescribesPinOrderDifference("Metal mounting tab is connected to OUTPUT."))
        #expect(!VariantComparator.noteDescribesPinOrderDifference(nil))

        let dfnComps = VariantComparator.compare(selectedVariantId: "udfn2020-6", in: ap3428)
        #expect(dfnComps.count == 2)
        #expect(dfnComps.allSatisfy { !$0.samePinCount })
    }

    @Test("VariantComparator ignores duplicate pin names and falls back to different pin counts when no same-count variant exists")
    func variantComparisonDuplicatesAndDifferentCounts() throws {
        let part = PartRecord(
            schema: 1,
            id: "test-dup",
            name: "TD1",
            manufacturer: "Test",
            category: .other,
            summary: "Test duplicate pins",
            aliases: [],
            datasheet: Datasheet(url: "https://example.com/td1.pdf"),
            pins: [
                "GND": PinInfo(type: .ground, desc: "Ground"),
                "VCC": PinInfo(type: .power, desc: "Supply"),
                "NC": PinInfo(type: .nc, desc: "No connect"),
                "IN": PinInfo(type: .input, desc: "Input"),
                "OUT": PinInfo(type: .output, desc: "Output")
            ],
            variants: [
                PartVariant(
                    id: "v-a",
                    label: "SOIC-8A",
                    package: PackageSpec(family: .dual, name: "SOIC-8", count: 8),
                    pins: [
                        VariantPin(n: "1", name: "IN"),
                        VariantPin(n: "2", name: "GND"),
                        VariantPin(n: "3", name: "GND"),
                        VariantPin(n: "4", name: "VCC"),
                        VariantPin(n: "5", name: "VCC"),
                        VariantPin(n: "6", name: "NC"),
                        VariantPin(n: "7", name: "NC"),
                        VariantPin(n: "8", name: "OUT")
                    ]
                ),
                PartVariant(
                    id: "v-b",
                    label: "SOIC-8B",
                    package: PackageSpec(family: .dual, name: "SOIC-8", count: 8),
                    pins: [
                        VariantPin(n: "1", name: "GND"),
                        VariantPin(n: "2", name: "VCC"),
                        VariantPin(n: "3", name: "IN"),
                        VariantPin(n: "4", name: "NC"),
                        VariantPin(n: "5", name: "OUT"),
                        VariantPin(n: "6", name: "GND"),
                        VariantPin(n: "7", name: "VCC"),
                        VariantPin(n: "8", name: "NC")
                    ]
                )
            ],
            specs: [],
            provenance: PartProvenance(status: .verified, extractor: "test", extractedAt: "2026-12-02")
        )

        let comps = VariantComparator.compare(selectedVariantId: "v-a", in: part)
        #expect(comps.count == 1)
        let diffNames = comps[0].differences.map(\.pinName)
        #expect(diffNames == ["IN", "OUT"])
        #expect(!diffNames.contains("GND"))
        #expect(!diffNames.contains("VCC"))
        #expect(!diffNames.contains("NC"))

        let diffCountPart = PartRecord(
            schema: 1,
            id: "test-diff-count",
            name: "TDC",
            manufacturer: "Test",
            category: .ldo,
            summary: "Different pin counts",
            aliases: [],
            datasheet: Datasheet(url: "https://example.com/tdc.pdf"),
            pins: [
                "IN": PinInfo(type: .power, desc: "In"),
                "OUT": PinInfo(type: .output, desc: "Out"),
                "GND": PinInfo(type: .ground, desc: "Ground"),
                "EN": PinInfo(type: .input, desc: "Enable")
            ],
            variants: [
                PartVariant(
                    id: "sot3",
                    label: "SOT-23-3",
                    package: PackageSpec(family: .sot, name: "SOT-23-3", count: 3),
                    pins: [
                        VariantPin(n: "1", name: "GND"),
                        VariantPin(n: "2", name: "OUT"),
                        VariantPin(n: "3", name: "IN")
                    ]
                ),
                PartVariant(
                    id: "sot5",
                    label: "SOT-23-5",
                    package: PackageSpec(family: .sot, name: "SOT-23-5", count: 5),
                    pins: [
                        VariantPin(n: "1", name: "IN"),
                        VariantPin(n: "2", name: "GND"),
                        VariantPin(n: "3", name: "EN"),
                        VariantPin(n: "4", name: "GND"),
                        VariantPin(n: "5", name: "OUT")
                    ]
                )
            ],
            specs: [],
            provenance: PartProvenance(status: .ai, extractor: "test", extractedAt: "2026-12-02")
        )

        let fallbackComps = VariantComparator.compare(selectedVariantId: "sot3", in: diffCountPart)
        #expect(fallbackComps.count == 1)
        #expect(!fallbackComps[0].samePinCount)
        #expect(fallbackComps[0].differences.map(\.pinName) == ["OUT", "IN"])
    }

    @Test("MarkingMatcher detects ambiguous markings across parts and variants and supports pin count filtering")
    func markingMatcherCandidates() throws {
        let entries: [IndexEntry] = [
            IndexEntry(
                id: "p1",
                name: "AP3428/A",
                manufacturer: "Diodes",
                category: .buckConverter,
                summary: "Buck",
                markings: ["L2J", "L2H"],
                packages: ["TSOT25", "U-DFN2020-6"],
                popularity: 80
            ),
            IndexEntry(
                id: "p2",
                name: "LP5907",
                manufacturer: "TI",
                category: .ldo,
                summary: "LDO",
                markings: ["l2j"],
                packages: ["SOT-23-5"],
                popularity: 70
            ),
            IndexEntry(
                id: "p3",
                name: "LM317",
                manufacturer: "TI",
                category: .linearRegulator,
                summary: "Regulator",
                markings: ["L2J"],
                packages: ["SOT-223"],
                popularity: 60
            ),
            IndexEntry(
                id: "p4",
                name: "UNIQUE",
                manufacturer: "Acme",
                category: .other,
                summary: "Single marking",
                markings: ["UNQ9"],
                packages: ["SOIC-8"],
                popularity: 50
            )
        ]

        #expect(MarkingMatcher.candidates(for: "unq9", in: entries) == nil)
        #expect(MarkingMatcher.candidates(for: "   ", in: entries) == nil)

        let unloadedGroup = try #require(MarkingMatcher.candidates(for: "l2j", in: entries))
        #expect(unloadedGroup.queryMarking == "L2J")
        #expect(unloadedGroup.candidates.count == 3)
        #expect(unloadedGroup.candidates.map(\.partId) == ["p1", "p2", "p3"])
        #expect(unloadedGroup.candidates[1].pinCount == 5)
        #expect(unloadedGroup.candidates[2].pinCount == 3)
        #expect(unloadedGroup.hasMultiplePinCounts)
        #expect(unloadedGroup.distinctPinCounts == [3, 5])
        #expect(unloadedGroup.filtered(pinCount: 5).map(\.partId) == ["p2"])
        #expect(unloadedGroup.filtered(pinCount: 3).map(\.partId) == ["p3"])

        let multiVariantRecord = PartRecord(
            schema: 1,
            id: "mv",
            name: "ATmega328P",
            manufacturer: "Microchip",
            category: .microcontroller,
            summary: "MCU",
            aliases: [],
            datasheet: Datasheet(url: "https://example.com/mv.pdf"),
            pins: ["VCC": PinInfo(type: .power, desc: "Supply")],
            variants: [
                PartVariant(
                    id: "dip-28",
                    label: "DIP-28",
                    marking: ["MEGA328P"],
                    package: PackageSpec(family: .dual, name: "DIP-28", count: 28),
                    pins: [VariantPin(n: "1", name: "VCC")]
                ),
                PartVariant(
                    id: "tqfp-32",
                    label: "TQFP-32",
                    marking: ["MEGA328P"],
                    package: PackageSpec(family: .quad, name: "TQFP-32", count: 32),
                    pins: [VariantPin(n: "1", name: "VCC")]
                )
            ],
            specs: [],
            provenance: PartProvenance(status: .ai, extractor: "test", extractedAt: "2026-12-02")
        )
        let singlePartEntries = [
            IndexEntry(
                id: "mv",
                name: "ATmega328P",
                manufacturer: "Microchip",
                category: .microcontroller,
                summary: "MCU",
                markings: ["MEGA328P"],
                packages: ["DIP-28", "TQFP-32"],
                popularity: 96
            )
        ]

        let variantGroup = try #require(
            MarkingMatcher.candidates(for: "mega328p", in: singlePartEntries, loadedParts: ["mv": multiVariantRecord])
        )
        #expect(variantGroup.candidates.count == 2)
        #expect(variantGroup.distinctPinCounts == [28, 32])
        #expect(variantGroup.filtered(pinCount: 32).first?.variantId == "tqfp-32")

        let samePins = [VariantPin(n: "1", name: "VCC")]
        let named = PartRecord(
            schema: 1,
            id: "ne",
            name: "NE555",
            manufacturer: "TI",
            category: .timer,
            summary: "Timer",
            aliases: [],
            datasheet: Datasheet(url: "https://example.com/ne.pdf"),
            pins: ["VCC": PinInfo(type: .power, desc: "Supply")],
            variants: ["SOIC-8", "SOP-8"].map { name in
                PartVariant(
                    id: name.lowercased(),
                    label: name,
                    marking: ["NE555", "N555"],
                    package: PackageSpec(family: .dual, name: name, count: 8),
                    pins: samePins
                )
            },
            specs: [],
            provenance: PartProvenance(status: .verified, extractor: "t", extractedAt: "2026-12-23")
        )
        let namedEntries = [
            IndexEntry(
                id: "ne",
                name: "NE555",
                manufacturer: "TI",
                category: .timer,
                summary: "Timer",
                aliases: [],
                markings: ["NE555", "N555"],
                packages: ["SOIC-8", "SOP-8"],
                popularity: 9
            )
        ]
        #expect(MarkingMatcher.candidates(for: "ne555", in: namedEntries, loadedParts: ["ne": named]) == nil)
        #expect(MarkingMatcher.candidates(for: "n555", in: namedEntries, loadedParts: ["ne": named]) == nil)

        #expect(MarkingMatcher.inferPinCount(fromPackageName: "SOT-23") == 3)
        #expect(MarkingMatcher.inferPinCount(fromPackageName: "SOT-23-5") == 5)
        #expect(MarkingMatcher.inferPinCount(fromPackageName: "TSOT25") == 5)
        #expect(MarkingMatcher.inferPinCount(fromPackageName: "LQFP-48") == 48)
    }

    @Test("DatasheetLink appends page fragment when known and preserves existing fragments and queries")
    func datasheetLinkPageFragment() throws {
        let withPage = try #require(DatasheetLink.url(from: "https://example.com/ds.pdf", page: 5))
        #expect(withPage.absoluteString == "https://example.com/ds.pdf#page=5")

        let withQuery = try #require(DatasheetLink.url(from: "https://example.com/ds.pdf?rev=2&lang=en", page: 12))
        #expect(withQuery.absoluteString == "https://example.com/ds.pdf?rev=2&lang=en#page=12")

        let existingFragment = try #require(DatasheetLink.url(from: "https://example.com/ds.pdf#pinout", page: 5))
        #expect(existingFragment.absoluteString == "https://example.com/ds.pdf#pinout")

        let existingPageFragment = try #require(DatasheetLink.url(from: "https://example.com/ds.pdf?a=1#page=2", page: 9))
        #expect(existingPageFragment.absoluteString == "https://example.com/ds.pdf?a=1#page=2")

        let nilPage = try #require(DatasheetLink.url(from: "https://example.com/ds.pdf?a=1", page: nil))
        #expect(nilPage.absoluteString == "https://example.com/ds.pdf?a=1")

        let zeroPage = try #require(DatasheetLink.url(from: "https://example.com/ds.pdf", page: 0))
        #expect(zeroPage.absoluteString == "https://example.com/ds.pdf")

        let negativePage = try #require(DatasheetLink.url(from: "https://example.com/ds.pdf", page: -4))
        #expect(negativePage.absoluteString == "https://example.com/ds.pdf")

        #expect(DatasheetLink.url(from: "not a valid url with spaces", page: 2) == nil)

        #expect(!ProvenanceStatus.checkLevelWords(for: .verified).isEmpty)
        #expect(!ProvenanceStatus.checkLevelWords(for: .crosschecked).isEmpty)
        #expect(!ProvenanceStatus.checkLevelWords(for: .ai).isEmpty)
        #expect(!ProvenanceStatus.checkLevelWords(for: nil).isEmpty)
    }
}
