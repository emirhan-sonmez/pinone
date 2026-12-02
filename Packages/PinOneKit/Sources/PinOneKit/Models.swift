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
    public let package: PackageSpec
    public let pins: [VariantPin]

    public init(
        id: String,
        label: String,
        orderable: [String]? = nil,
        marking: [String]? = nil,
        note: String? = nil,
        package: PackageSpec,
        pins: [VariantPin]
    ) {
        self.id = id
        self.label = label
        self.orderable = orderable
        self.marking = marking
        self.note = note
        self.package = package
        self.pins = pins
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
    public let status: ProvenanceStatus
    public let extractor: String
    public let extractedAt: String
    public let checks: [String]?

    public init(
        status: ProvenanceStatus,
        extractor: String,
        extractedAt: String,
        checks: [String]? = nil
    ) {
        self.status = status
        self.extractor = extractor
        self.extractedAt = extractedAt
        self.checks = checks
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

    public init(
        id: String,
        name: String,
        manufacturer: String,
        category: PartCategory,
        summary: String,
        aliases: [String] = [],
        markings: [String] = [],
        packages: [String] = [],
        popularity: Int = 0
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
    }
}
