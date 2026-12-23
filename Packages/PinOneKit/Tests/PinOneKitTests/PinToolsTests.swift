import Foundation
import Testing
@testable import PinOneKit

@Suite("Provenance status, pin matching, export, and reporting")
struct PinToolsTests {
    @Test("Provenance status decodes known, unknown, null, and missing values leniently on PartProvenance")
    func provenanceStatusDecodingPart() throws {
        func decodeProvenance(_ json: String) throws -> PartProvenance {
            try JSONDecoder().decode(PartProvenance.self, from: Data(json.utf8))
        }

        let ai = try decodeProvenance(#"{"status":"ai","extractor":"e","extracted_at":"2026-12-02"}"#)
        #expect(ai.status == .ai)
        #expect(ai.status?.isConfirmed == false)

        let crosschecked = try decodeProvenance(#"{"status":"crosschecked","extractor":"e","extracted_at":"2026-12-02"}"#)
        #expect(crosschecked.status == .crosschecked)
        #expect(crosschecked.status?.isConfirmed == true)

        let verified = try decodeProvenance(#"{"status":"verified","extractor":"e","extracted_at":"2026-12-02"}"#)
        #expect(verified.status == .verified)
        #expect(verified.status?.isConfirmed == true)

        let unknown = try decodeProvenance(#"{"status":"future-tier","extractor":"e","extracted_at":"2026-12-02"}"#)
        #expect(unknown.status == nil)

        let nullStatus = try decodeProvenance(#"{"status":null,"extractor":"e","extracted_at":"2026-12-02"}"#)
        #expect(nullStatus.status == nil)

        let missing = try decodeProvenance(#"{"extractor":"e","extracted_at":"2026-12-02"}"#)
        #expect(missing.status == nil)

        let wrongType = try decodeProvenance(#"{"status":42,"extractor":"e","extracted_at":"2026-12-02"}"#)
        #expect(wrongType.status == nil)
    }

    @Test("Provenance status decodes known, unknown, null, and missing values leniently on IndexEntry")
    func provenanceStatusDecodingIndex() throws {
        func entryJSON(statusField: String?) -> Data {
            let statusPart = statusField.map { ",\"status\":\($0)" } ?? ""
            let raw = """
            {"id":"p1","name":"P1","manufacturer":"M","category":"ldo","summary":"s","aliases":[],"markings":[],"packages":[],"popularity":1\(statusPart)}
            """
            return Data(raw.utf8)
        }

        #expect(try JSONDecoder().decode(IndexEntry.self, from: entryJSON(statusField: #""ai""#)).status == .ai)
        #expect(try JSONDecoder().decode(IndexEntry.self, from: entryJSON(statusField: #""crosschecked""#)).status == .crosschecked)
        #expect(try JSONDecoder().decode(IndexEntry.self, from: entryJSON(statusField: #""verified""#)).status == .verified)
        #expect(try JSONDecoder().decode(IndexEntry.self, from: entryJSON(statusField: #""experimental""#)).status == nil)
        #expect(try JSONDecoder().decode(IndexEntry.self, from: entryJSON(statusField: "null")).status == nil)
        #expect(try JSONDecoder().decode(IndexEntry.self, from: entryJSON(statusField: nil)).status == nil)
        #expect(try JSONDecoder().decode(IndexEntry.self, from: entryJSON(statusField: "123")).status == nil)
    }

    @Test("PinMatcher handles case-insensitive names, descriptions, and exact pin numbers")
    func pinMatcherBehavior() throws {
        let definitions: [String: PinInfo] = [
            "PB7/SDA": PinInfo(type: .io, desc: "I2C1 data line"),
            "PB6/SCL": PinInfo(type: .io, desc: "I2C1 clock line"),
            "PA2": PinInfo(type: .io, desc: "USART2_TX, ADC12_IN2"),
            "PA12": PinInfo(type: .io, desc: "USB D+ line"),
            "PC12": PinInfo(type: .io, desc: "General purpose IO 112"),
            "GND": PinInfo(type: .ground, desc: "Thermal ground pad")
        ]
        let variant = PartVariant(
            id: "qfp",
            label: "QFP",
            package: PackageSpec(family: .quad, name: "QFP", count: 5, exposedPad: "GND"),
            pins: [
                VariantPin(n: "1", name: "PB7/SDA"),
                VariantPin(n: "2", name: "PB6/SCL"),
                VariantPin(n: "12", name: "PA2"),
                VariantPin(n: "33", name: "PA12"),
                VariantPin(n: "112", name: "PC12")
            ]
        )

        #expect(PinMatcher.match(query: "", variant: variant, pinDefinitions: definitions) == nil)
        #expect(PinMatcher.match(query: "   ", variant: variant, pinDefinitions: definitions) == nil)

        let sdaUpper = try #require(PinMatcher.match(query: "SDA", variant: variant, pinDefinitions: definitions))
        #expect(sdaUpper.matchedPinNumbers == ["1"])
        #expect(sdaUpper.singleMatchedPinName == "PB7/SDA")
        #expect(!sdaUpper.matchesExposedPad)

        let sdaLower = try #require(PinMatcher.match(query: "sda", variant: variant, pinDefinitions: definitions))
        #expect(sdaLower.matchedPinNumbers == ["1"])
        #expect(sdaLower.singleMatchedPinName == "PB7/SDA")

        let exactNumber = try #require(PinMatcher.match(query: "12", variant: variant, pinDefinitions: definitions))
        #expect(exactNumber.matchedPinNumbers == ["12"])
        #expect(exactNumber.singleMatchedPinName == "PA2")
        #expect(!exactNumber.matchedPinNumbers.contains("112"))
        #expect(!exactNumber.matchedPinNumbers.contains("33"))

        let pin112 = try #require(PinMatcher.match(query: "112", variant: variant, pinDefinitions: definitions))
        #expect(pin112.matchedPinNumbers == ["112"])
        #expect(pin112.singleMatchedPinName == "PC12")

        let byDescMultiple = try #require(PinMatcher.match(query: "i2c1", variant: variant, pinDefinitions: definitions))
        #expect(byDescMultiple.matchedPinNumbers == ["1", "2"])
        #expect(byDescMultiple.singleMatchedPinName == nil)
        #expect(byDescMultiple.matchCount == 2)

        let byDescSingle = try #require(PinMatcher.match(query: "usart2_tx", variant: variant, pinDefinitions: definitions))
        #expect(byDescSingle.matchedPinNumbers == ["12"])
        #expect(byDescSingle.singleMatchedPinName == "PA2")

        let padOnly = try #require(PinMatcher.match(query: "thermal", variant: variant, pinDefinitions: definitions))
        #expect(padOnly.matchedPinNumbers.isEmpty)
        #expect(padOnly.matchesExposedPad)
        #expect(padOnly.singleMatchedPinName == "GND")

        let none = try #require(PinMatcher.match(query: "nonexistent", variant: variant, pinDefinitions: definitions))
        #expect(none.isEmpty)
        #expect(none.singleMatchedPinName == nil)
    }

    @Test("PinMatcher matches grid coordinates exactly")
    func pinMatcherGridCoordinates() throws {
        let definitions: [String: PinInfo] = [
            "VIN": PinInfo(type: .power, desc: "Input"),
            "VOUT": PinInfo(type: .output, desc: "Output")
        ]
        let variant = PartVariant(
            id: "bga",
            label: "BGA",
            package: PackageSpec(family: .grid, name: "BGA", count: 2, grid: [1, 12]),
            pins: [
                VariantPin(n: "A1", name: "VIN"),
                VariantPin(n: "A12", name: "VOUT")
            ]
        )

        let a1 = try #require(PinMatcher.match(query: "a1", variant: variant, pinDefinitions: definitions))
        #expect(a1.matchedPinNumbers == ["A1"])
        #expect(a1.singleMatchedPinName == "VIN")
    }

    @Test("PinListExporter formats TSV lines with sanitized descriptions and exposed pad")
    func pinListExportTSV() {
        let definitions: [String: PinInfo] = [
            "EN": PinInfo(type: .input, desc: "Enable\tinput\nactive high"),
            "GND": PinInfo(type: .ground, desc: "Ground"),
            "LX": PinInfo(type: .switchNode, desc: "Switch node")
        ]
        let variant = PartVariant(
            id: "dfn",
            label: "DFN-3",
            package: PackageSpec(family: .dual, name: "DFN-3", count: 3, exposedPad: "GND"),
            pins: [
                VariantPin(n: "1", name: "EN"),
                VariantPin(n: "2", name: "LX"),
                VariantPin(n: "3", name: "NC")
            ]
        )

        let tsv = PinListExporter.tsv(variant: variant, pinDefinitions: definitions)
        let lines = tsv.split(separator: "\n", omittingEmptySubsequences: false).map(String.init)
        #expect(lines.count == 4)
        #expect(lines[0] == "1\tEN\tEnable input active high")
        #expect(lines[1] == "2\tLX\tSwitch node")
        #expect(lines[2] == "3\tNC\t")
        #expect(lines[3] == "EP\tGND\tGround")
    }

    @Test("PinListExporter uses TAB label for single-row packages with exposed pad")
    func pinListExportSingleTab() {
        let definitions: [String: PinInfo] = [
            "ADJ": PinInfo(type: .input, desc: "Adjust"),
            "VOUT": PinInfo(type: .output, desc: "Output")
        ]
        let variant = PartVariant(
            id: "to220",
            label: "TO-220",
            package: PackageSpec(family: .single, name: "TO-220", count: 2, exposedPad: "VOUT"),
            pins: [
                VariantPin(n: "1", name: "ADJ"),
                VariantPin(n: "2", name: "VOUT")
            ]
        )

        let lines = PinListExporter.tsv(variant: variant, pinDefinitions: definitions)
            .split(separator: "\n")
            .map(String.init)
        #expect(lines == [
            "1\tADJ\tAdjust",
            "2\tVOUT\tOutput",
            "TAB\tVOUT\tOutput"
        ])
    }

    @Test("PinReport builds mailto URL without personal data")
    func pinReportMailto() throws {
        let url = try #require(
            PinReport.mailtoURL(
                partId: "stm32f103c8",
                variantId: "lqfp-48",
                appVersion: "0.3 (5)",
                dataVersion: "v2026-12",
                partRev: "r4",
                selectedPin: "PA9 (Pin 30)"
            )
        )
        let components = try #require(URLComponents(url: url, resolvingAgainstBaseURL: false))
        #expect(components.scheme == "mailto")
        #expect(components.path == "pinone@emirhansonmez.com")

        let queryMap = Dictionary(uniqueKeysWithValues: (components.queryItems ?? []).map { ($0.name, $0.value ?? "") })
        #expect(queryMap["subject"]?.contains("stm32f103c8") == true)
        #expect(queryMap["subject"]?.contains("lqfp-48") == true)

        let body = try #require(queryMap["body"])
        #expect(body.contains("App version: 0.3 (5)"))
        #expect(body.contains("Data version: v2026-12"))
        #expect(body.contains("Part rev: r4"))
        #expect(body.contains("Selected pin: PA9 (Pin 30)"))
        #expect(body.hasSuffix("\n\n"))

        let urlNoPin = try #require(
            PinReport.mailtoURL(
                partId: "ap3428",
                variantId: "tsot25",
                appVersion: "0.3 (5)",
                dataVersion: nil,
                partRev: nil,
                selectedPin: nil
            )
        )
        let bodyNoPin = try #require(
            URLComponents(url: urlNoPin, resolvingAgainstBaseURL: false)?
                .queryItems?
                .first(where: { $0.name == "body" })?
                .value
        )
        #expect(!bodyNoPin.contains("Selected pin:"))
        #expect(bodyNoPin.contains("Data version: bundled"))
        #expect(bodyNoPin.contains("Part rev: none"))
    }
}
