import Foundation

public enum PartCategory: String, Codable, Sendable, Hashable, CaseIterable {
    case buckConverter = "buck-converter"
    case boostConverter = "boost-converter"
    case buckBoost = "buck-boost"
    case ldo = "ldo"
    case linearRegulator = "linear-regulator"
    case voltageReference = "voltage-reference"
    case pmic = "pmic"
    case batteryCharger = "battery-charger"
    case loadSwitch = "load-switch"
    case gateDriver = "gate-driver"
    case motorDriver = "motor-driver"
    case ledDriver = "led-driver"
    case opamp = "opamp"
    case comparator = "comparator"
    case instrumentationAmp = "instrumentation-amp"
    case audioAmp = "audio-amp"
    case adc = "adc"
    case dac = "dac"
    case microcontroller = "microcontroller"
    case fpga = "fpga"
    case memory = "memory"
    case interface = "interface"
    case usb = "usb"
    case can = "can"
    case rs485 = "rs485"
    case ethernet = "ethernet"
    case rf = "rf"
    case sensor = "sensor"
    case timer = "timer"
    case logic = "logic"
    case levelShifter = "level-shifter"
    case muxSwitch = "mux-switch"
    case esdProtection = "esd-protection"
    case optocoupler = "optocoupler"
    case transistor = "transistor"
    case mosfet = "mosfet"
    case diode = "diode"
    case clock = "clock"
    case other = "other"
}

public enum PinType: String, Codable, Sendable, Hashable, CaseIterable {
    case power
    case ground
    case input
    case output
    case io
    case analog
    case switchNode = "switch"
    case clock
    case nc
    case thermal
    case other
}

public enum PackageFamily: String, Codable, Sendable, Hashable, CaseIterable {
    case dual
    case quad
    case sot
    case single
    case grid
}

public enum CalculatorType: String, Codable, Sendable, Hashable, CaseIterable {
    case fbDivider = "fb-divider"
    case lm317Adj = "lm317-adj"
    case ne555Astable = "ne555-astable"
    case rcFilter = "rc-filter"
}

public enum ProvenanceStatus: String, Codable, Sendable, Hashable, CaseIterable {
    case ai
    case crosschecked
    case verified

    public var isConfirmed: Bool {
        switch self {
        case .verified, .crosschecked:
            return true
        case .ai:
            return false
        }
    }

    public static func checkLevelWords(for status: ProvenanceStatus?) -> String {
        switch status {
        case .verified:
            return "Verified (individually checked against the datasheet)"
        case .crosschecked:
            return "Cross-checked (confirmed by a second independent source)"
        case .ai, nil:
            return "Unconfirmed (read automatically from the datasheet; verify before soldering)"
        }
    }
}

public struct Datasheet: Codable, Sendable, Hashable {
    public let url: String
    public let doc: String?
    public let rev: String?
    public let date: String?

    public init(url: String, doc: String? = nil, rev: String? = nil, date: String? = nil) {
        self.url = url
        self.doc = doc
        self.rev = rev
        self.date = date
    }
}

public struct PinInfo: Codable, Sendable, Hashable {
    public let type: PinType
    public let desc: String

    public init(type: PinType, desc: String) {
        self.type = type
        self.desc = desc
    }
}

public struct PackageSpec: Codable, Sendable, Hashable {
    public let family: PackageFamily
    public let name: String
    public let count: Int
    public let bodyMm: [Double]?
    public let pitchMm: Double?
    public let exposedPad: String?
    public let grid: [Int]?

    public init(
        family: PackageFamily,
        name: String,
        count: Int,
        bodyMm: [Double]? = nil,
        pitchMm: Double? = nil,
        exposedPad: String? = nil,
        grid: [Int]? = nil
    ) {
        self.family = family
        self.name = name
        self.count = count
        self.bodyMm = bodyMm
        self.pitchMm = pitchMm
        self.exposedPad = exposedPad
        self.grid = grid
    }

    enum CodingKeys: String, CodingKey {
        case family
        case name
        case count
        case bodyMm = "body_mm"
        case pitchMm = "pitch_mm"
        case exposedPad = "exposed_pad"
        case grid
    }
}

public struct VariantPin: Codable, Sendable, Hashable {
    public let n: String
    public let name: String

    public init(n: String, name: String) {
        self.n = n
        self.name = name
    }
}

public struct PartVariant: Codable, Sendable, Hashable, Identifiable {
    public let id: String
    public let label: String
    public let orderable: [String]?
    public let marking: [String]?
    public let note: String?
    public let page: Int?
    public let package: PackageSpec
    public let pins: [VariantPin]

    public init(
        id: String,
        label: String,
        orderable: [String]? = nil,
        marking: [String]? = nil,
        note: String? = nil,
        page: Int? = nil,
        package: PackageSpec,
        pins: [VariantPin]
    ) {
        self.id = id
        self.label = label
        self.orderable = orderable
        self.marking = marking
        self.note = note
        self.page = (page ?? 0) >= 1 ? page : nil
        self.package = package
        self.pins = pins
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        self.id = try container.decode(String.self, forKey: .id)
        self.label = try container.decode(String.self, forKey: .label)
        self.orderable = try container.decodeIfPresent([String].self, forKey: .orderable)
        self.marking = try container.decodeIfPresent([String].self, forKey: .marking)
        self.note = try container.decodeIfPresent(String.self, forKey: .note)
        if let decodedPage = try? container.decodeIfPresent(Int.self, forKey: .page), decodedPage >= 1 {
            self.page = decodedPage
        } else {
            self.page = nil
        }
        self.package = try container.decode(PackageSpec.self, forKey: .package)
        self.pins = try container.decode([VariantPin].self, forKey: .pins)
    }

    enum CodingKeys: String, CodingKey {
        case id
        case label
        case orderable
        case marking
        case note
        case page
        case package
        case pins
    }
}

public struct PartSpec: Codable, Sendable, Hashable, Identifiable {
    public let key: String
    public let label: String
    public let min: Double?
    public let typ: Double?
    public let max: Double?
    public let text: String?
    public let unit: String

    public var id: String { key }

    public var formattedValue: String {
        if let text, !text.isEmpty {
            return text
        }
        let suffix = unit.isEmpty ? "" : " \(unit)"
        if let min, let max {
            return "\(Self.trimNumber(min))–\(Self.trimNumber(max))\(suffix)"
        }
        if let typ {
            return "\(Self.trimNumber(typ))\(suffix)"
        }
        if let max {
            return "≤ \(Self.trimNumber(max))\(suffix)"
        }
        if let min {
            return "≥ \(Self.trimNumber(min))\(suffix)"
        }
        return "—"
    }

    private static func trimNumber(_ value: Double) -> String {
        if value == value.rounded() && abs(value) < Double(Int.max) {
            return String(Int(value))
        }
        return String(format: "%g", value)
    }

    public init(
        key: String,
        label: String,
        min: Double? = nil,
        typ: Double? = nil,
        max: Double? = nil,
        text: String? = nil,
        unit: String
    ) {
        self.key = key
        self.label = label
        self.min = min
        self.typ = typ
        self.max = max
        self.text = text
        self.unit = unit
    }
}

public struct PartCalculator: Codable, Sendable, Hashable {
    public let type: CalculatorType
    public let vref: Double?
    public let vinMin: Double?
    public let vinMax: Double?
    public let rTop: String?
    public let rBottom: String?
    public let iadjUa: Double?
    public let notes: [String]?

    public init(
        type: CalculatorType,
        vref: Double? = nil,
        vinMin: Double? = nil,
        vinMax: Double? = nil,
        rTop: String? = nil,
        rBottom: String? = nil,
        iadjUa: Double? = nil,
        notes: [String]? = nil
    ) {
        self.type = type
        self.vref = vref
        self.vinMin = vinMin
        self.vinMax = vinMax
        self.rTop = rTop
        self.rBottom = rBottom
        self.iadjUa = iadjUa
        self.notes = notes
    }

    enum CodingKeys: String, CodingKey {
        case type
        case vref
        case vinMin = "vin_min"
        case vinMax = "vin_max"
        case rTop = "r_top"
        case rBottom = "r_bottom"
        case iadjUa = "iadj_ua"
        case notes
    }
}

public struct PartProvenance: Codable, Sendable, Hashable {
    public let status: ProvenanceStatus?
    public let extractor: String
    public let extractedAt: String
    public let checks: [String]?

    public init(
        status: ProvenanceStatus? = nil,
        extractor: String,
        extractedAt: String,
        checks: [String]? = nil
    ) {
        self.status = status
        self.extractor = extractor
        self.extractedAt = extractedAt
        self.checks = checks
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        if let raw = try? container.decodeIfPresent(String.self, forKey: .status) {
            self.status = ProvenanceStatus(rawValue: raw)
        } else {
            self.status = nil
        }
        self.extractor = try container.decode(String.self, forKey: .extractor)
        self.extractedAt = try container.decode(String.self, forKey: .extractedAt)
        self.checks = try container.decodeIfPresent([String].self, forKey: .checks)
    }

    enum CodingKeys: String, CodingKey {
        case status
        case extractor
        case extractedAt = "extracted_at"
        case checks
    }
}

public struct PartRecord: Codable, Sendable, Hashable, Identifiable {
    public let schema: Int
    public let id: String
    public let name: String
    public let manufacturer: String
    public let category: PartCategory
    public let summary: String
    public let aliases: [String]
    public let popularity: Int?
    public let datasheet: Datasheet
    public let pins: [String: PinInfo]
    public let variants: [PartVariant]
    public let specs: [PartSpec]
    public let calculators: [PartCalculator]?
    public let provenance: PartProvenance

    public var effectivePopularity: Int { popularity ?? 0 }

    public func preferredVariant(forQuery query: String) -> PartVariant? {
        let normalized = SearchNormalizer.normalize(query)
        guard !normalized.isEmpty else { return nil }

        for variant in variants {
            if let orderables = variant.orderable {
                for orderable in orderables where SearchNormalizer.normalize(orderable) == normalized {
                    return variant
                }
            }
        }

        for variant in variants {
            if let markings = variant.marking {
                for marking in markings where SearchNormalizer.normalize(marking) == normalized {
                    return variant
                }
            }
        }

        if normalized.count >= 4 {
            var prefixMatch: PartVariant?
            var prefixCount = 0
            for variant in variants {
                let matchesOrderable = (variant.orderable ?? []).contains {
                    SearchNormalizer.normalize($0).hasPrefix(normalized)
                }
                if matchesOrderable {
                    prefixMatch = variant
                    prefixCount += 1
                    if prefixCount > 1 { break }
                }
            }
            if prefixCount == 1 {
                return prefixMatch
            }

            let normalizedName = SearchNormalizer.normalize(name)
            var reverseMatch: PartVariant?
            var reverseCount = 0
            for variant in variants {
                let matchesOrderable = (variant.orderable ?? []).contains { raw in
                    let normOrderable = SearchNormalizer.normalize(raw)
                    return normOrderable.count >= 4
                        && normOrderable != normalizedName
                        && normalized.hasPrefix(normOrderable)
                }
                if matchesOrderable {
                    reverseMatch = variant
                    reverseCount += 1
                    if reverseCount > 1 { break }
                }
            }
            if reverseCount == 1 {
                return reverseMatch
            }
        }

        return nil
    }

    public func preferredVariantId(forQuery query: String) -> String? {
        preferredVariant(forQuery: query)?.id
    }

    public init(
        schema: Int,
        id: String,
        name: String,
        manufacturer: String,
        category: PartCategory,
        summary: String,
        aliases: [String],
        popularity: Int? = nil,
        datasheet: Datasheet,
        pins: [String: PinInfo],
        variants: [PartVariant],
        specs: [PartSpec],
        calculators: [PartCalculator]? = nil,
        provenance: PartProvenance
    ) {
        self.schema = schema
        self.id = id
        self.name = name
        self.manufacturer = manufacturer
        self.category = category
        self.summary = summary
        self.aliases = aliases
        self.popularity = popularity
        self.datasheet = datasheet
        self.pins = pins
        self.variants = variants
        self.specs = specs
        self.calculators = calculators
        self.provenance = provenance
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        self.schema = try container.decode(Int.self, forKey: .schema)
        self.id = try container.decode(String.self, forKey: .id)
        self.name = try container.decode(String.self, forKey: .name)
        self.manufacturer = try container.decode(String.self, forKey: .manufacturer)
        self.category = (try? container.decodeIfPresent(PartCategory.self, forKey: .category)) ?? .other
        self.summary = try container.decode(String.self, forKey: .summary)
        self.aliases = try container.decode([String].self, forKey: .aliases)
        self.popularity = try container.decodeIfPresent(Int.self, forKey: .popularity)
        self.datasheet = try container.decode(Datasheet.self, forKey: .datasheet)
        self.pins = try container.decode([String: PinInfo].self, forKey: .pins)
        self.variants = try container.decode([PartVariant].self, forKey: .variants)
        self.specs = try container.decode([PartSpec].self, forKey: .specs)
        self.calculators = try container.decodeIfPresent([PartCalculator].self, forKey: .calculators)
        self.provenance = try container.decode(PartProvenance.self, forKey: .provenance)
    }

    enum CodingKeys: String, CodingKey {
        case schema
        case id
        case name
        case manufacturer
        case category
        case summary
        case aliases
        case popularity
        case datasheet
        case pins
        case variants
        case specs
        case calculators
        case provenance
    }
}

public struct IndexEntry: Codable, Sendable, Hashable, Identifiable {
    public let id: String
    public let name: String
    public let manufacturer: String
    public let category: PartCategory
    public let summary: String
    public let aliases: [String]
    public let markings: [String]
    public let packages: [String]
    public let popularity: Int
    public let status: ProvenanceStatus?
    public let rev: String?

    public init(
        id: String,
        name: String,
        manufacturer: String,
        category: PartCategory,
        summary: String,
        aliases: [String] = [],
        markings: [String] = [],
        packages: [String] = [],
        popularity: Int = 0,
        status: ProvenanceStatus? = nil,
        rev: String? = nil
    ) {
        self.id = id
        self.name = name
        self.manufacturer = manufacturer
        self.category = category
        self.summary = summary
        self.aliases = aliases
        self.markings = markings
        self.packages = packages
        self.popularity = popularity
        self.status = status
        self.rev = rev
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        self.id = try container.decode(String.self, forKey: .id)
        self.name = try container.decode(String.self, forKey: .name)
        self.manufacturer = try container.decode(String.self, forKey: .manufacturer)
        self.category = (try? container.decodeIfPresent(PartCategory.self, forKey: .category)) ?? .other
        self.summary = try container.decode(String.self, forKey: .summary)
        self.aliases = try container.decode([String].self, forKey: .aliases)
        self.markings = try container.decode([String].self, forKey: .markings)
        self.packages = try container.decode([String].self, forKey: .packages)
        self.popularity = try container.decode(Int.self, forKey: .popularity)
        if let raw = try? container.decodeIfPresent(String.self, forKey: .status) {
            self.status = ProvenanceStatus(rawValue: raw)
        } else {
            self.status = nil
        }
        self.rev = try container.decodeIfPresent(String.self, forKey: .rev)
    }

    enum CodingKeys: String, CodingKey {
        case id
        case name
        case manufacturer
        case category
        case summary
        case aliases
        case markings
        case packages
        case popularity
        case status
        case rev
    }
}

extension PartCategory {
    public init(from decoder: Decoder) throws {
        let container = try decoder.singleValueContainer()
        if container.decodeNil() {
            self = .other
            return
        }
        if let raw = try? container.decode(String.self),
           let known = PartCategory(rawValue: raw) {
            self = known
        } else {
            self = .other
        }
    }
}

extension PinType {
    public init(from decoder: Decoder) throws {
        let raw = try decoder.singleValueContainer().decode(String.self)
        self = PinType(rawValue: raw) ?? .other
    }
}
