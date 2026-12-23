import Foundation

public struct PinMatchResult: Sendable, Equatable {
    public let matchedPinNumbers: Set<String>
    public let matchesExposedPad: Bool
    public let singleMatchedPinName: String?

    public var isEmpty: Bool {
        matchedPinNumbers.isEmpty && !matchesExposedPad
    }

    public var matchCount: Int {
        matchedPinNumbers.count + (matchesExposedPad ? 1 : 0)
    }

    public init(
        matchedPinNumbers: Set<String>,
        matchesExposedPad: Bool,
        singleMatchedPinName: String?
    ) {
        self.matchedPinNumbers = matchedPinNumbers
        self.matchesExposedPad = matchesExposedPad
        self.singleMatchedPinName = singleMatchedPinName
    }
}

public enum PinMatcher {
    public static func match(
        query: String,
        variant: PartVariant,
        pinDefinitions: [String: PinInfo]
    ) -> PinMatchResult? {
        let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return nil }

        let needle = trimmed.lowercased()
        let isPureDigits = needle.unicodeScalars.allSatisfy { scalar in
            scalar.value >= 48 && scalar.value <= 57
        }

        var matchedNumbers: Set<String> = []
        var lastMatchedName: String?

        for pin in variant.pins {
            let numberMatches = pin.n.lowercased() == needle
            let textMatches: Bool
            if isPureDigits {
                textMatches = false
            } else {
                let nameMatches = pin.name.lowercased().contains(needle)
                let descMatches = pinDefinitions[pin.name]?.desc.lowercased().contains(needle) ?? false
                textMatches = nameMatches || descMatches
            }

            if numberMatches || textMatches {
                matchedNumbers.insert(pin.n)
                lastMatchedName = pin.name
            }
        }

        var padMatches = false
        if !isPureDigits, let padName = variant.package.exposedPad {
            let nameMatches = padName.lowercased().contains(needle)
            let descMatches = pinDefinitions[padName]?.desc.lowercased().contains(needle) ?? false
            padMatches = nameMatches || descMatches
        }

        let singleName: String?
        if matchedNumbers.count == 1 && !padMatches {
            singleName = lastMatchedName
        } else if matchedNumbers.isEmpty && padMatches {
            singleName = variant.package.exposedPad
        } else {
            singleName = nil
        }

        return PinMatchResult(
            matchedPinNumbers: matchedNumbers,
            matchesExposedPad: padMatches,
            singleMatchedPinName: singleName
        )
    }
}

public enum PinListExporter {
    public static func tsv(variant: PartVariant, pinDefinitions: [String: PinInfo]) -> String {
        var lines: [String] = []
        lines.reserveCapacity(variant.pins.count + (variant.package.exposedPad == nil ? 0 : 1))

        for pin in variant.pins {
            let desc = sanitize(pinDefinitions[pin.name]?.desc ?? "")
            lines.append("\(pin.n)\t\(pin.name)\t\(desc)")
        }

        if let padName = variant.package.exposedPad {
            let padLabel = variant.package.family == .single ? "TAB" : "EP"
            let desc = sanitize(pinDefinitions[padName]?.desc ?? "")
            lines.append("\(padLabel)\t\(padName)\t\(desc)")
        }

        return lines.joined(separator: "\n")
    }

    private static func sanitize(_ text: String) -> String {
        text
            .replacingOccurrences(of: "\t", with: " ")
            .replacingOccurrences(of: "\r\n", with: " ")
            .replacingOccurrences(of: "\n", with: " ")
            .replacingOccurrences(of: "\r", with: " ")
            .trimmingCharacters(in: .whitespaces)
    }
}

public enum PinReport {
    public static let recipient = "pinone@emirhansonmez.com"

    public static func mailtoURL(
        partId: String,
        variantId: String,
        appVersion: String,
        dataVersion: String?,
        partRev: String?,
        selectedPin: String?
    ) -> URL? {
        let subject = "Pin One issue: \(partId) (\(variantId))"
        var lines: [String] = [
            "App version: \(appVersion)",
            "Data version: \(dataVersion ?? "bundled")",
            "Part rev: \(partRev ?? "none")"
        ]
        if let selectedPin, !selectedPin.isEmpty {
            lines.append("Selected pin: \(selectedPin)")
        }
        lines.append("")
        lines.append("")

        var components = URLComponents()
        components.scheme = "mailto"
        components.path = recipient
        components.queryItems = [
            URLQueryItem(name: "subject", value: subject),
            URLQueryItem(name: "body", value: lines.joined(separator: "\n"))
        ]
        return components.url
    }
}
