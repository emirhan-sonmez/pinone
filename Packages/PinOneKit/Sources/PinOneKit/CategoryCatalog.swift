import Foundation

public enum CategoryGroupID: String, CaseIterable, Codable, Sendable, Hashable, Identifiable {
    case powerSupply = "power-supply"
    case drivers = "drivers"
    case converters = "converters"
    case amplifiers = "amplifiers"
    case microcontrollers = "microcontrollers"
    case memory = "memory"
    case communication = "communication"
    case sensors = "sensors"
    case logicTiming = "logic-timing"
    case discretesProtection = "discretes-protection"
    case other = "other"

    public var id: String { rawValue }
}

public struct CategoryGroup: Sendable, Hashable, Identifiable {
    public let id: CategoryGroupID
    public let title: String
    public let symbolName: String
    public let description: String
    public let categories: [PartCategory]

    public var isSingleCategory: Bool {
        categories.count == 1
    }

    public init(
        id: CategoryGroupID,
        title: String,
        symbolName: String,
        description: String,
        categories: [PartCategory]
    ) {
        self.id = id
        self.title = title
        self.symbolName = symbolName
        self.description = description
        self.categories = categories
    }
}

public enum PartSortOrder: String, CaseIterable, Codable, Sendable, Hashable, Identifiable {
    case popularity
    case name

    public var id: String { rawValue }

    public var title: String {
        switch self {
        case .popularity:
            return "Common first"
        case .name:
            return "A to Z"
        }
    }
}

public struct FacetCount: Sendable, Hashable, Identifiable {
    public let value: String
    public let count: Int

    public var id: String { value }

    public init(value: String, count: Int) {
        self.value = value
        self.count = count
    }
}

public struct CategoryGroupSummary: Sendable, Hashable, Identifiable {
    public let group: CategoryGroup
    public let count: Int
    public let activeCategories: [PartCategory]

    public var id: CategoryGroupID { group.id }

    public var directCategory: PartCategory? {
        if group.categories.count == 1 {
            return group.categories.first
        }
        if activeCategories.count == 1 {
            return activeCategories.first
        }
        return nil
    }

    public init(group: CategoryGroup, count: Int, activeCategories: [PartCategory]) {
        self.group = group
        self.count = count
        self.activeCategories = activeCategories
    }
}

public struct CategorySummary: Sendable, Hashable, Identifiable {
    public let category: PartCategory
    public let count: Int
    public let examplePartNames: [String]

    public var id: PartCategory { category }

    public init(category: PartCategory, count: Int, examplePartNames: [String]) {
        self.category = category
        self.count = count
        self.examplePartNames = examplePartNames
    }
}

public extension PartCategory {
    var displayTitle: String {
        switch self {
        case .buckConverter:
            return "Buck converters (step-down)"
        case .boostConverter:
            return "Boost converters (step-up)"
        case .buckBoost:
            return "Buck-boost converters"
        case .ldo:
            return "LDO regulators"
        case .linearRegulator:
            return "Linear regulators"
        case .voltageReference:
            return "Voltage references"
        case .pmic:
            return "PMICs"
        case .batteryCharger:
            return "Battery chargers"
        case .loadSwitch:
            return "Load switches"
        case .motorDriver:
            return "Motor drivers"
        case .gateDriver:
            return "Gate drivers"
        case .ledDriver:
            return "LED drivers"
        case .adc:
            return "ADCs (analog-to-digital)"
        case .dac:
            return "DACs (digital-to-analog)"
        case .levelShifter:
            return "Level shifters"
        case .opamp:
            return "Op-amps"
        case .instrumentationAmp:
            return "Instrumentation amplifiers"
        case .audioAmp:
            return "Audio amplifiers"
        case .comparator:
            return "Comparators"
        case .microcontroller:
            return "Microcontrollers"
        case .fpga:
            return "FPGAs"
        case .memory:
            return "Memory ICs"
        case .usb:
            return "USB bridges and controllers"
        case .can:
            return "CAN transceivers"
        case .rs485:
            return "RS-485 transceivers"
        case .ethernet:
            return "Ethernet PHYs and controllers"
        case .rf:
            return "RF and wireless ICs"
        case .interface:
            return "Interface and bus ICs"
        case .sensor:
            return "Sensors"
        case .logic:
            return "Logic ICs"
        case .muxSwitch:
            return "Analog switches and muxes"
        case .timer:
            return "Timers"
        case .clock:
            return "Clocks and oscillators"
        case .mosfet:
            return "MOSFETs"
        case .transistor:
            return "Transistors"
        case .diode:
            return "Diodes and rectifiers"
        case .optocoupler:
            return "Optocouplers"
        case .esdProtection:
            return "ESD and surge protection"
        case .other:
            return "Other parts"
        }
    }

    var groupID: CategoryGroupID {
        CategoryCatalog.groupID(for: self)
    }

    var group: CategoryGroup {
        CategoryCatalog.group(for: self)
    }
}

public enum CategoryCatalog {
    public static let groups: [CategoryGroup] = [
        CategoryGroup(
            id: .powerSupply,
            title: "Power supply",
            symbolName: "bolt",
            description: "Switching regulators, LDOs, references, chargers, and load switches",
            categories: [
                .buckConverter,
                .boostConverter,
                .buckBoost,
                .ldo,
                .linearRegulator,
                .voltageReference,
                .pmic,
                .batteryCharger,
                .loadSwitch
            ]
        ),
        CategoryGroup(
            id: .drivers,
            title: "Motor, gate and LED drivers",
            symbolName: "gearshape.2",
            description: "H-bridges, MOSFET gate drivers, and constant-current LED drivers",
            categories: [.motorDriver, .gateDriver, .ledDriver]
        ),
        CategoryGroup(
            id: .converters,
            title: "Converters (ADC, DAC, level)",
            symbolName: "arrow.left.arrow.right",
            description: "Analog-to-digital, digital-to-analog, and logic-level translators",
            categories: [.adc, .dac, .levelShifter]
        ),
        CategoryGroup(
            id: .amplifiers,
            title: "Amplifiers and comparators",
            symbolName: "waveform",
            description: "Op-amps, instrumentation, audio amplifiers, and voltage comparators",
            categories: [.opamp, .instrumentationAmp, .audioAmp, .comparator]
        ),
        CategoryGroup(
            id: .microcontrollers,
            title: "Microcontrollers and FPGAs",
            symbolName: "cpu",
            description: "MCUs, programmable logic, and embedded processors",
            categories: [.microcontroller, .fpga]
        ),
        CategoryGroup(
            id: .memory,
            title: "Memory",
            symbolName: "memorychip",
            description: "Flash, EEPROM, SRAM, and non-volatile storage",
            categories: [.memory]
        ),
        CategoryGroup(
            id: .communication,
            title: "Communication",
            symbolName: "antenna.radiowaves.left.and.right",
            description: "USB, CAN, RS-485, Ethernet, RF, and serial bus interfaces",
            categories: [.usb, .can, .rs485, .ethernet, .rf, .interface]
        ),
        CategoryGroup(
            id: .sensors,
            title: "Sensors",
            symbolName: "gyroscope",
            description: "Temperature, current, motion, magnetic, and environmental sensors",
            categories: [.sensor]
        ),
        CategoryGroup(
            id: .logicTiming,
            title: "Logic, timing and switches",
            symbolName: "switch.2",
            description: "74-series logic, timers, clocks, and analog multiplexers",
            categories: [.logic, .muxSwitch, .timer, .clock]
        ),
        CategoryGroup(
            id: .discretesProtection,
            title: "Discretes and protection",
            symbolName: "shield",
            description: "MOSFETs, BJTs, diodes, optocouplers, and ESD protection",
            categories: [.mosfet, .transistor, .diode, .optocoupler, .esdProtection]
        ),
        CategoryGroup(
            id: .other,
            title: "Other",
            symbolName: "square.grid.2x2",
            description: "Specialty and uncategorized integrated circuits",
            categories: [.other]
        )
    ]

    private static let groupsByID: [CategoryGroupID: CategoryGroup] = Dictionary(
        uniqueKeysWithValues: groups.map { ($0.id, $0) }
    )

    private static let groupIDByCategory: [PartCategory: CategoryGroupID] = {
        var map: [PartCategory: CategoryGroupID] = [:]
        for group in groups {
            for category in group.categories {
                map[category] = group.id
            }
        }
        return map
    }()

    public static func group(for id: CategoryGroupID) -> CategoryGroup {
        groupsByID[id] ?? groups[groups.count - 1]
    }

    public static func groupID(for category: PartCategory) -> CategoryGroupID {
        groupIDByCategory[category] ?? .other
    }

    public static func group(for category: PartCategory) -> CategoryGroup {
        group(for: groupID(for: category))
    }
}
