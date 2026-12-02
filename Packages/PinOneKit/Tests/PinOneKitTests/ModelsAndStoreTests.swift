import Foundation
import Testing
@testable import PinOneKit

@Suite("Models and PartStore")
struct ModelsAndStoreTests {
    @Test("Decodes ap3428 sample part accurately")
    func decodeAP3428() throws {
        let packageRoot = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .deletingLastPathComponent()
        let partURL = packageRoot.appendingPathComponent("App/Resources/SampleData/parts/ap3428.json")
        let data = try Data(contentsOf: partURL)
        let part = try JSONDecoder().decode(PartRecord.self, from: data)

        #expect(part.schema == 1)
        #expect(part.id == "ap3428")
        #expect(part.name == "AP3428/A")
        #expect(part.manufacturer == "Diodes Incorporated")
        #expect(part.category == .buckConverter)
        #expect(part.popularity == 40)
        #expect(part.pins.count == 6)
        #expect(part.pins["LX"]?.type == .switchNode)
        #expect(part.pins["VIN"]?.type == .power)
        #expect(part.variants.count == 3)
        #expect(part.variants[0].package.family == .sot)
        #expect(part.variants[0].marking == ["L2H", "BC"])
        #expect(part.variants[1].note != nil)
        #expect(part.variants[2].package.exposedPad == "GND")
        #expect(part.variants[2].package.bodyMm == [2.0, 2.0])
        #expect(part.specs.count == 8)
        #expect(part.calculators?.first?.type == .fbDivider)
        #expect(part.calculators?.first?.vref == 0.6)
        #expect(part.provenance.status == .verified)
        #expect(part.provenance.extractedAt == "2026-12-02")
    }

    @Test("BundledPartStore loads and caches index and parts")
    func bundledPartStoreCaches() async throws {
        let tempDir = FileManager.default.temporaryDirectory
            .appendingPathComponent("pinone-store-\(UUID().uuidString)", isDirectory: true)
        let sampleDir = tempDir.appendingPathComponent("SampleData", isDirectory: true)
        let partsDir = sampleDir.appendingPathComponent("parts", isDirectory: true)
        try FileManager.default.createDirectory(at: partsDir, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: tempDir) }

        let entry = IndexEntry(
            id: "test-part",
            name: "TP100",
            manufacturer: "Acme Semi",
            category: .ldo,
            summary: "Test linear regulator",
            aliases: ["TP100A"],
            markings: ["T1A"],
            packages: ["SOT-23-3"],
            popularity: 55
        )
        let indexURL = sampleDir.appendingPathComponent("index.json")
        try JSONEncoder().encode([entry]).write(to: indexURL)

        let record = PartRecord(
            schema: 1,
            id: "test-part",
            name: "TP100",
            manufacturer: "Acme Semi",
            category: .ldo,
            summary: "Test linear regulator",
            aliases: ["TP100A"],
            popularity: 55,
            datasheet: Datasheet(url: "https://example.com/tp100.pdf"),
            pins: [
                "GND": PinInfo(type: .ground, desc: "Ground"),
                "OUT": PinInfo(type: .output, desc: "Regulated output"),
                "IN": PinInfo(type: .power, desc: "Input supply")
            ],
            variants: [
                PartVariant(
                    id: "sot23-3",
                    label: "SOT-23-3",
                    package: PackageSpec(family: .sot, name: "SOT-23-3", count: 3),
                    pins: [
                        VariantPin(n: "1", name: "GND"),
                        VariantPin(n: "2", name: "OUT"),
                        VariantPin(n: "3", name: "IN")
                    ]
                )
            ],
            specs: [PartSpec(key: "vin", label: "Input voltage", min: 2.5, max: 6.0, unit: "V")],
            provenance: PartProvenance(status: .ai, extractor: "test", extractedAt: "2026-12-02")
        )
        let partURL = partsDir.appendingPathComponent("test-part.json")
        try JSONEncoder().encode(record).write(to: partURL)

        let store = BundledPartStore(directory: tempDir)
        let firstIndex = try await store.index()
        let firstPart = try await store.part(id: "test-part")
        #expect(firstIndex == [entry])
        #expect(firstPart == record)

        try FileManager.default.removeItem(at: indexURL)
        try FileManager.default.removeItem(at: partURL)

        let cachedIndex = try await store.index()
        let cachedPart = try await store.part(id: "test-part")
        #expect(cachedIndex == [entry])
        #expect(cachedPart == record)

        await store.clearCache()
        await #expect(throws: PartStoreError.self) {
            _ = try await store.part(id: "test-part")
        }
        await #expect(throws: PartStoreError.invalidPartIdentifier("../secret")) {
            _ = try await store.part(id: "../secret")
        }
    }

    @Test("All bundled sample parts decode, lay out, and search accurately")
    func allBundledSampleParts() async throws {
        let packageRoot = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .deletingLastPathComponent()
        let sampleDataDir = packageRoot.appendingPathComponent("App/Resources/SampleData")
        let store = BundledPartStore(directory: sampleDataDir)
        let index = try await store.index()

        #expect(index.count == 10)

        for entry in index {
            let record = try await store.part(id: entry.id)
            #expect(record.id == entry.id)
            #expect(!record.variants.isEmpty)
            for variant in record.variants {
                let geo = PinLayout.layout(for: variant)
                #expect(geo.pins.count == variant.package.count)
                for pin in variant.pins {
                    #expect(record.pins[pin.name] != nil)
                }
            }
        }

        let engine = SearchEngine(entries: index)
        #expect(engine.search("ap3248").first?.entry.id == "ap3428")
        #expect(engine.search("AP3428KTTR-G1").first?.entry.id == "ap3428")
        #expect(engine.search("l2h").first?.entry.id == "ap3428")
        #expect(engine.search("ne 555").first?.entry.id == "ne555")
        #expect(engine.search("lm358dr").first?.entry.id == "lm358")
        #expect(engine.search("atmega328p-pu").first?.entry.id == "atmega328p")
        #expect(engine.search("stm32f103").first?.entry.id == "stm32f103c8")
        #expect(engine.search("74hc595n").first?.entry.id == "74hc595")
        #expect(engine.search("ch340g").first?.entry.id == "ch340g")
        #expect(engine.search("lp5907").first?.entry.id == "lp5907")
        #expect(engine.search("l2j").first?.entry.id == "ap3428")
        #expect(engine.search("l2j").first?.matchKind == .exactMarking)
        #expect(engine.search("lm3").map(\.entry.id) == ["lm358", "lm317"])

        let preloaded = try await store.preloadAllParts()
        #expect(store.isLocalBundled)
        #expect(preloaded.count == index.count)

        let batch = await store.parts(ids: ["ne555", "lm317", "ne555", "does-not-exist"])
        #expect(batch.count == 2)
        #expect(batch["ne555"]?.name == "NE555")
        #expect(batch["lm317"]?.name == "LM317")
    }

    @Test("PartSpec formats text as-is without appending unit")
    func specTextFormatting() {
        let textWithUnit = PartSpec(key: "vout", label: "Output voltage", min: 0.6, text: "0.6 V to VIN", unit: "V")
        #expect(textWithUnit.formattedValue == "0.6 V to VIN")

        let textRange = PartSpec(key: "vout2", label: "Output options", text: "ADJ, 1.5-5.0", unit: "V")
        #expect(textRange.formattedValue == "ADJ, 1.5-5.0")

        let numericRange = PartSpec(key: "vin", label: "Input voltage", min: 2.5, max: 5.5, unit: "V")
        #expect(numericRange.formattedValue == "2.5–5.5 V")

        let numericMax = PartSpec(key: "iout", label: "Output current", max: 1, unit: "A")
        #expect(numericMax.formattedValue == "≤ 1 A")

        let numericMin = PartSpec(key: "ilim", label: "Peak current limit", min: 1.3, unit: "A")
        #expect(numericMin.formattedValue == "≥ 1.3 A")

        let numericTyp = PartSpec(key: "fsw", label: "Switching frequency", typ: 1.5, unit: "MHz")
        #expect(numericTyp.formattedValue == "1.5 MHz")
    }
}
