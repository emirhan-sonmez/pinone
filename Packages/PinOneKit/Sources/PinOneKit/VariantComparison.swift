import Foundation

public struct PinNumberDifference: Sendable, Equatable, Hashable, Identifiable {
    public let pinName: String
    public let selectedPinNumber: String
    public let otherPinNumber: String

    public var id: String { "\(pinName)-\(selectedPinNumber)-\(otherPinNumber)" }

    public init(pinName: String, selectedPinNumber: String, otherPinNumber: String) {
        self.pinName = pinName
        self.selectedPinNumber = selectedPinNumber
        self.otherPinNumber = otherPinNumber
    }
}

public struct VariantPinComparison: Sendable, Equatable, Hashable, Identifiable {
    public let otherVariantId: String
    public let otherVariantLabel: String
    public let otherPackageName: String
    public let samePinCount: Bool
    public let differences: [PinNumberDifference]

    public var id: String { otherVariantId }

    public init(
        otherVariantId: String,
        otherVariantLabel: String,
        otherPackageName: String,
        samePinCount: Bool,
        differences: [PinNumberDifference]
    ) {
        self.otherVariantId = otherVariantId
        self.otherVariantLabel = otherVariantLabel
        self.otherPackageName = otherPackageName
        self.samePinCount = samePinCount
        self.differences = differences
    }
}

public enum VariantComparator {
    public static func compare(
        selectedVariantId: String,
        in part: PartRecord
    ) -> [VariantPinComparison] {
        guard let selected = part.variants.first(where: { $0.id == selectedVariantId }) else {
            return []
        }
        return compare(selected: selected, among: part.variants)
    }

    public static func compare(
        selected: PartVariant,
        among variants: [PartVariant]
    ) -> [VariantPinComparison] {
        let others = variants.filter { $0.id != selected.id }
        guard !others.isEmpty else { return [] }

        let sameCountOthers = others.filter { $0.package.count == selected.package.count }
        let useSameCount = !sameCountOthers.isEmpty
        let targets = useSameCount ? sameCountOthers : others

        let selectedUnique = uniquePinNumbersByName(in: selected)
        guard !selectedUnique.isEmpty else { return [] }

        var comparisons: [VariantPinComparison] = []
        for other in targets {
            let otherUnique = uniquePinNumbersByName(in: other)
            var diffs: [PinNumberDifference] = []
            for pin in selected.pins {
                guard let selectedNumber = selectedUnique[pin.name],
                      let otherNumber = otherUnique[pin.name],
                      selectedNumber != otherNumber else {
                    continue
                }
                diffs.append(
                    PinNumberDifference(
                        pinName: pin.name,
                        selectedPinNumber: selectedNumber,
                        otherPinNumber: otherNumber
                    )
                )
            }
            if !diffs.isEmpty {
                comparisons.append(
                    VariantPinComparison(
                        otherVariantId: other.id,
                        otherVariantLabel: other.label,
                        otherPackageName: other.package.name,
                        samePinCount: useSameCount,
                        differences: diffs
                    )
                )
            }
        }
        return comparisons
    }

    public static func warningSummary(for comparison: VariantPinComparison) -> String {
        let examples = comparison.differences
            .prefix(2)
            .map { "\($0.pinName) is pin \($0.selectedPinNumber) here, pin \($0.otherPinNumber) there" }
            .joined(separator: "; ")
        if examples.isEmpty {
            return "Pin order differs from \(comparison.otherVariantLabel)"
        }
        return "Pin order differs from \(comparison.otherVariantLabel): \(examples)"
    }

    public static func noteDescribesPinOrderDifference(_ note: String?) -> Bool {
        guard let raw = note?.trimmingCharacters(in: .whitespacesAndNewlines), !raw.isEmpty else {
            return false
        }
        let lower = raw.lowercased()
        if lower.contains("pin order") || lower.contains("pinout differs") || lower.contains("different pinout") {
            return true
        }
        if lower.contains("pin") && (lower.contains("different") || lower.contains("differs") || lower.contains("swapped")) {
            return true
        }
        return false
    }

    private static func uniquePinNumbersByName(in variant: PartVariant) -> [String: String] {
        var counts: [String: Int] = [:]
        var numberByName: [String: String] = [:]
        counts.reserveCapacity(variant.pins.count)
        numberByName.reserveCapacity(variant.pins.count)
        for pin in variant.pins {
            counts[pin.name, default: 0] += 1
            numberByName[pin.name] = pin.n
        }
        return numberByName.filter { counts[$0.key] == 1 }
    }
}
