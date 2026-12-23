import Foundation
import Testing
@testable import PinOneKit

@Suite("CategoryCatalog and lenient category decoding")
struct CategoryCatalogTests {
    @Test("Every PartCategory appears in exactly one group and groups follow exact order")
    func everyCategoryInExactlyOneGroup() {
        #expect(CategoryCatalog.groups.count == 11)
        #expect(CategoryCatalog.groups.map(\.id) == [
            .powerSupply,
            .drivers,
            .converters,
            .amplifiers,
            .microcontrollers,
            .memory,
            .communication,
            .sensors,
            .logicTiming,
            .discretesProtection,
            .other
        ])

        var seen: [PartCategory: Int] = [:]
        for group in CategoryCatalog.groups {
            #expect(!group.title.isEmpty)
            #expect(!group.symbolName.isEmpty)
            #expect(!group.description.isEmpty)
            #expect(!group.categories.isEmpty)
            for category in group.categories {
                seen[category, default: 0] += 1
                #expect(category.groupID == group.id)
                #expect(category.group.id == group.id)
                #expect(!category.displayTitle.isEmpty)
            }
        }

        for category in PartCategory.allCases {
            #expect(seen[category] == 1)
        }
        #expect(seen.count == PartCategory.allCases.count)
    }

    @Test("Counts per group and category, non-empty groups, and category summaries work")
    func countsAndSummaries() {
        let entries = [
            IndexEntry(id: "ap3428", name: "AP3428", manufacturer: "Diodes", category: .buckConverter, summary: "Buck", packages: ["TSOT25"], popularity: 40),
            IndexEntry(id: "lm2596", name: "LM2596", manufacturer: "TI", category: .buckConverter, summary: "Buck", packages: ["TO-263"], popularity: 95),
            IndexEntry(id: "mp1584", name: "MP1584", manufacturer: "MPS", category: .buckConverter, summary: "Buck", packages: ["SOIC-8"], popularity: 80),
            IndexEntry(id: "tps5430", name: "TPS5430", manufacturer: "TI", category: .buckConverter, summary: "Buck", packages: ["SOIC-8"], popularity: 70),
            IndexEntry(id: "ams1117", name: "AMS1117", manufacturer: "AMS", category: .ldo, summary: "LDO", packages: ["SOT-223"], popularity: 92),
            IndexEntry(id: "w25q32", name: "W25Q32", manufacturer: "Winbond", category: .memory, summary: "NOR Flash", packages: ["SOIC-8"], popularity: 90)
        ]

        let catCounts = CategoryCatalog.categoryCounts(in: entries)
        #expect(catCounts[.buckConverter] == 4)
        #expect(catCounts[.ldo] == 1)
        #expect(catCounts[.memory] == 1)
        #expect(catCounts[.adc] == nil)

        let grpCounts = CategoryCatalog.groupCounts(in: entries)
        #expect(grpCounts[.powerSupply] == 5)
        #expect(grpCounts[.memory] == 1)
        #expect(grpCounts[.sensors] == nil)

        let nonEmpty = CategoryCatalog.nonEmptyGroups(in: entries)
        #expect(nonEmpty.map(\.id) == [.powerSupply, .memory])
        #expect(nonEmpty[0].directCategory == nil)
        #expect(nonEmpty[1].directCategory == .memory)

        let powerSummaries = CategoryCatalog.categorySummaries(for: .powerSupply, in: entries)
        #expect(powerSummaries.map(\.category) == [.buckConverter, .ldo])
        #expect(powerSummaries[0].count == 4)
        #expect(powerSummaries[0].examplePartNames == ["LM2596", "MP1584", "TPS5430"])
        #expect(powerSummaries[1].count == 1)
        #expect(powerSummaries[1].examplePartNames == ["AMS1117"])
    }

    @Test("Parts filtering by manufacturer, package, query and sorting works with natural order")
    func filteringAndSorting() {
        let entries = [
            IndexEntry(id: "lm2596", name: "LM2596", manufacturer: "Texas Instruments", category: .buckConverter, summary: "3A buck", aliases: ["LM2596S"], packages: ["TO-263", "TO-220"], popularity: 90),
            IndexEntry(id: "lm358", name: "LM358", manufacturer: "Texas Instruments", category: .opamp, summary: "Dual op-amp", packages: ["DIP-8", "SOIC-8"], popularity: 95),
            IndexEntry(id: "lm324", name: "LM324", manufacturer: "STMicroelectronics", category: .opamp, summary: "Quad op-amp", packages: ["SOIC-14"], popularity: 85),
            IndexEntry(id: "lm2904", name: "LM2904", manufacturer: "Texas Instruments", category: .opamp, summary: "Dual automotive op-amp", packages: ["SOIC-8", "SOIC-8"], popularity: 70),
            IndexEntry(id: "lm741", name: "LM741", manufacturer: "Texas Instruments", category: .opamp, summary: "Single op-amp", packages: ["DIP-8"], popularity: 80)
        ]

        let opampsByPop = CategoryCatalog.parts(in: entries, category: .opamp, sort: .popularity)
        #expect(opampsByPop.map(\.name) == ["LM358", "LM324", "LM741", "LM2904"])

        let opampsByName = CategoryCatalog.parts(in: entries, category: .opamp, sort: .name)
        #expect(opampsByName.map(\.name) == ["LM324", "LM358", "LM741", "LM2904"])

        #expect(CategoryCatalog.naturalNameLessThan("LM358", "LM2596"))
        #expect(!CategoryCatalog.naturalNameLessThan("LM2596", "LM358"))
        #expect(CategoryCatalog.naturalNameLessThan("74HC04", "74HC595"))
        #expect(CategoryCatalog.naturalNameLessThan("STM32F103C8", "STM32F407VG"))

        let tiOnly = CategoryCatalog.filter(entries: opampsByPop, manufacturer: "Texas Instruments", sort: .name)
        #expect(tiOnly.map(\.name) == ["LM358", "LM741", "LM2904"])

        let soic8 = CategoryCatalog.filter(entries: opampsByPop, package: "SOIC-8", sort: .popularity)
        #expect(soic8.map(\.name) == ["LM358", "LM2904"])

        let tiAndDip8 = CategoryCatalog.filter(entries: opampsByPop, manufacturer: "Texas Instruments", package: "DIP-8", sort: .name)
        #expect(tiAndDip8.map(\.name) == ["LM358", "LM741"])

        let queryFiltered = CategoryCatalog.filter(entries: opampsByPop, query: "automotive")
        #expect(queryFiltered.map(\.id) == ["lm2904"])

        let mfgCounts = CategoryCatalog.manufacturerCounts(in: opampsByPop)
        #expect(mfgCounts == [
            FacetCount(value: "Texas Instruments", count: 3),
            FacetCount(value: "STMicroelectronics", count: 1)
        ])

        let pkgCounts = CategoryCatalog.packageCounts(in: opampsByPop)
        #expect(pkgCounts == [
            FacetCount(value: "DIP-8", count: 2),
            FacetCount(value: "SOIC-8", count: 2),
            FacetCount(value: "SOIC-14", count: 1)
        ])
    }

    @Test("IndexEntry and PartRecord decode unknown, missing, null, and non-string categories as other")
    func lenientCategoryDecoding() throws {
        let indexJSON = """
        [
          {
            "id": "known",
            "name": "KNOWN1",
            "manufacturer": "Acme",
            "category": "rs485",
            "summary": "RS-485 transceiver",
            "aliases": [],
            "markings": [],
            "packages": ["SOIC-8"],
            "popularity": 50
          },
          {
            "id": "future",
            "name": "FUTURE1",
            "manufacturer": "Acme",
            "category": "quantum-flux-driver",
            "summary": "Future category",
            "aliases": [],
            "markings": [],
            "packages": ["QFN-16"],
            "popularity": 40
          },
          {
            "id": "missing",
            "name": "MISSING1",
            "manufacturer": "Acme",
            "summary": "Missing category field",
            "aliases": [],
            "markings": [],
            "packages": ["SOIC-8"],
            "popularity": 30
          },
          {
            "id": "nullcat",
            "name": "NULL1",
            "manufacturer": "Acme",
            "category": null,
            "summary": "Null category",
            "aliases": [],
            "markings": [],
            "packages": ["SOIC-8"],
            "popularity": 20
          },
          {
            "id": "numcat",
            "name": "NUM1",
            "manufacturer": "Acme",
            "category": 42,
            "summary": "Wrong type category",
            "aliases": [],
            "markings": [],
            "packages": ["SOIC-8"],
            "popularity": 10
          }
        ]
        """

        let decodedEntries = try JSONDecoder().decode([IndexEntry].self, from: Data(indexJSON.utf8))
        #expect(decodedEntries.count == 5)
        #expect(decodedEntries[0].category == .rs485)
        #expect(decodedEntries[1].category == .other)
        #expect(decodedEntries[2].category == .other)
        #expect(decodedEntries[3].category == .other)
        #expect(decodedEntries[4].category == .other)

        func makePartJSON(categoryFragment: String) -> Data {
            let text = """
            {
              "schema": 1,
              "id": "p1",
              "name": "P1",
              "manufacturer": "Acme",
              \(categoryFragment)
              "summary": "Test part",
              "aliases": [],
              "datasheet": { "url": "https://example.com/p1.pdf" },
              "pins": { "GND": { "type": "ground", "desc": "Ground" } },
              "variants": [
                {
                  "id": "v1",
                  "label": "SOT-23-3",
                  "package": { "family": "sot", "name": "SOT-23-3", "count": 3 },
                  "pins": [
                    { "n": "1", "name": "GND" },
                    { "n": "2", "name": "GND" },
                    { "n": "3", "name": "GND" }
                  ]
                }
              ],
              "specs": [],
              "provenance": { "status": "ai", "extractor": "test", "extracted_at": "2026-12-23" }
            }
            """
            return Data(text.utf8)
        }

        let decoder = JSONDecoder()
        let knownPart = try decoder.decode(PartRecord.self, from: makePartJSON(categoryFragment: "\"category\": \"ldo\","))
        let unknownPart = try decoder.decode(PartRecord.self, from: makePartJSON(categoryFragment: "\"category\": \"brand-new-kind\","))
        let missingPart = try decoder.decode(PartRecord.self, from: makePartJSON(categoryFragment: ""))
        let nullPart = try decoder.decode(PartRecord.self, from: makePartJSON(categoryFragment: "\"category\": null,"))
        let wrongTypePart = try decoder.decode(PartRecord.self, from: makePartJSON(categoryFragment: "\"category\": 99,"))

        #expect(knownPart.category == .ldo)
        #expect(unknownPart.category == .other)
        #expect(missingPart.category == .other)
        #expect(nullPart.category == .other)
        #expect(wrongTypePart.category == .other)
    }

    @Test("Category operations handle 20,000 entries under 50 ms each")
    func twentyThousandEntriesPerformance() {
        let categories = PartCategory.allCases
        let manufacturers = ["Texas Instruments", "STMicroelectronics", "Microchip", "Analog Devices", "Diodes Incorporated", "NXP", "Infineon", "onsemi"]
        let packages = ["SOIC-8", "SOT-23-5", "QFN-16", "LQFP-48", "DIP-8", "TO-220", "TSSOP-14", "DFN-6"]

        let prefixes = ["TPS", "TLV", "MAX", "LTC", "LM", "INA", "MCP", "STM", "SN74", "MP"]
        var entries: [IndexEntry] = []
        entries.reserveCapacity(20_000)
        for i in 0..<20_000 {
            let category = categories[i % categories.count]
            let mfg = manufacturers[i % manufacturers.count]
            let pkg1 = packages[i % packages.count]
            let pkg2 = packages[(i + 3) % packages.count]
            let pfx = prefixes[i % prefixes.count]
            let number = ((i * 73) % 20_000) + 1
            entries.append(
                IndexEntry(
                    id: "part-\(i)",
                    name: "\(pfx)\(number)",
                    manufacturer: mfg,
                    category: category,
                    summary: "Synthetic part \(i)",
                    aliases: [],
                    markings: [],
                    packages: [pkg1, pkg2],
                    popularity: (i * 17) % 100
                )
            )
        }

        let clock = ContinuousClock()
        func fastest(_ work: () -> Void) -> Duration {
            (0..<3).map { _ in clock.measure(work) }.min() ?? .seconds(60)
        }

        let countsDuration = fastest {
            let groups = CategoryCatalog.nonEmptyGroups(in: entries)
            #expect(groups.count == 11)
        }
        #expect(countsDuration < .milliseconds(50))

        let summariesDuration = fastest {
            let summaries = CategoryCatalog.categorySummaries(for: .powerSupply, in: entries)
            #expect(summaries.count == 9)
        }
        #expect(summariesDuration < .milliseconds(50))

        var buckParts: [IndexEntry] = []
        let partsDuration = fastest {
            buckParts = CategoryCatalog.parts(in: entries, category: .buckConverter, sort: .name)
        }
        #expect(!buckParts.isEmpty)
        #expect(partsDuration < .milliseconds(50))

        let filterDuration = fastest {
            let filtered = CategoryCatalog.filter(
                entries: entries,
                query: "LM12",
                manufacturer: "Texas Instruments",
                package: "SOIC-8",
                sort: .name
            )
            #expect(!filtered.isEmpty)
        }
        #expect(filterDuration < .milliseconds(50))

        let sortAllByNameDuration = fastest {
            let sorted = CategoryCatalog.sort(entries, by: .name)
            #expect(sorted.count == 20_000)
        }
        #expect(sortAllByNameDuration < .milliseconds(50))
    }

    @Test("Packed natural sort matches pairwise compareNatural across edge cases")
    func naturalSortEdgeCases() {
        let names = [
            "LM2596", "LM358", "lm358", "LM0358", "LM358A", "LM358-N",
            "74HC595", "74HC04", "74HC14", "74HC00",
            "ABCDEFGHIJKL123", "ABCDEFGHIJKL45", "ABCDEFGHIJKL-1", "ABCDEFGHIJKLA", "ABCDEFGHIJKL",
            "BIG99999999999999", "BIG99999999999998", "BIG100",
            "STM32F103C8", "STM32F407VG", "STM32F030F4", "ATmega328P", "ATmega8A"
        ]
        let entries = names.enumerated().map { idx, name in
            IndexEntry(id: "id-\(idx)", name: name, manufacturer: "M", category: .other, summary: "S", popularity: idx % 5)
        }

        let sortedByFast = CategoryCatalog.sort(entries, by: .name)
        let sortedByDirect = entries.sorted { lhs, rhs in
            let cmp = CategoryCatalog.compareNatural(lhs.name, rhs.name)
            return cmp != 0 ? cmp < 0 : lhs.id < rhs.id
        }
        #expect(sortedByFast.map(\.id) == sortedByDirect.map(\.id))

        let sortedPopFast = CategoryCatalog.sort(entries, by: .popularity)
        let sortedPopDirect = entries.sorted { lhs, rhs in
            if lhs.popularity != rhs.popularity {
                return lhs.popularity > rhs.popularity
            }
            let cmp = CategoryCatalog.compareNatural(lhs.name, rhs.name)
            return cmp != 0 ? cmp < 0 : lhs.id < rhs.id
        }
        #expect(sortedPopFast.map(\.id) == sortedPopDirect.map(\.id))
    }
}
