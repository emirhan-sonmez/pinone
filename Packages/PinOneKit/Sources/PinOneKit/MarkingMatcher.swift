import Foundation

public struct MarkingCandidate: Sendable, Equatable, Hashable, Identifiable {
    public let partId: String
    public let partName: String
    public let manufacturer: String
    public let summary: String
    public let variantId: String?
    public let variantLabel: String?
    public let packageName: String
    public let pinCount: Int?
    public let matchedMarking: String
    public let status: ProvenanceStatus?

    public var id: String {
        if let variantId {
            return "\(partId)::\(variantId)"
        }
        return "\(partId)::\(packageName)"
    }

    public init(
        partId: String,
        partName: String,
        manufacturer: String,
        summary: String,
        variantId: String? = nil,
        variantLabel: String? = nil,
        packageName: String,
        pinCount: Int? = nil,
        matchedMarking: String,
        status: ProvenanceStatus? = nil
    ) {
        self.partId = partId
        self.partName = partName
        self.manufacturer = manufacturer
        self.summary = summary
        self.variantId = variantId
        self.variantLabel = variantLabel
        self.packageName = packageName
        self.pinCount = pinCount
        self.matchedMarking = matchedMarking
        self.status = status
    }
}

public struct MarkingMatchGroup: Sendable, Equatable {
    public let queryMarking: String
    public let candidates: [MarkingCandidate]

    public var distinctPinCounts: [Int] {
        Array(Set(candidates.compactMap(\.pinCount))).sorted()
    }

    public var hasMultiplePinCounts: Bool {
        distinctPinCounts.count > 1
    }

    public func filtered(pinCount: Int?) -> [MarkingCandidate] {
        guard let pinCount else { return candidates }
        return candidates.filter { $0.pinCount == pinCount }
    }

    public init(queryMarking: String, candidates: [MarkingCandidate]) {
        self.queryMarking = queryMarking
        self.candidates = candidates
    }
}

private struct PinMapKey: Hashable {
    let count: Int
    let pins: [VariantPin]
}

public enum MarkingMatcher {
    public static func matchingEntries(for query: String, in entries: [IndexEntry]) -> [IndexEntry] {
        let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return [] }

        return entries
            .filter { entry in
                entry.markings.contains { $0.caseInsensitiveCompare(trimmed) == .orderedSame }
            }
            .sorted { lhs, rhs in
                if lhs.popularity != rhs.popularity {
                    return lhs.popularity > rhs.popularity
                }
                if lhs.name != rhs.name {
                    return lhs.name < rhs.name
                }
                return lhs.id < rhs.id
            }
    }

    public static func candidates(
        for query: String,
        in entries: [IndexEntry],
        loadedParts: [String: PartRecord] = [:]
    ) -> MarkingMatchGroup? {
        let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return nil }

        let matchedEntries = matchingEntries(for: trimmed, in: entries).filter { !isNamed(trimmed, $0) }
        guard !matchedEntries.isEmpty else { return nil }

        var allCandidates: [MarkingCandidate] = []
        var displayMarking: String?

        for entry in matchedEntries {
            let entryMarking = entry.markings.first { $0.caseInsensitiveCompare(trimmed) == .orderedSame }
                ?? trimmed.uppercased()
            if displayMarking == nil {
                displayMarking = entryMarking
            }

            if let record = loadedParts[entry.id] {
                let matchingVariants = record.variants.filter { variant in
                    (variant.marking ?? []).contains { $0.caseInsensitiveCompare(trimmed) == .orderedSame }
                }
                if !matchingVariants.isEmpty {
                    var seenPinMaps: Set<PinMapKey> = []
                    for variant in matchingVariants where seenPinMaps.insert(PinMapKey(count: variant.package.count, pins: variant.pins)).inserted {
                        let variantMarking = (variant.marking ?? []).first {
                            $0.caseInsensitiveCompare(trimmed) == .orderedSame
                        } ?? entryMarking
                        allCandidates.append(
                            MarkingCandidate(
                                partId: entry.id,
                                partName: record.name,
                                manufacturer: record.manufacturer,
                                summary: record.summary,
                                variantId: variant.id,
                                variantLabel: variant.label,
                                packageName: variant.package.name,
                                pinCount: variant.package.count,
                                matchedMarking: variantMarking,
                                status: record.provenance.status ?? entry.status
                            )
                        )
                    }
                    continue
                }
            }

            let packageDisplay = entry.packages.isEmpty ? "Unknown package" : entry.packages.joined(separator: ", ")
            let inferredCount = entry.packages.count == 1 ? inferPinCount(fromPackageName: entry.packages[0]) : nil
            allCandidates.append(
                MarkingCandidate(
                    partId: entry.id,
                    partName: entry.name,
                    manufacturer: entry.manufacturer,
                    summary: entry.summary,
                    variantId: nil,
                    variantLabel: nil,
                    packageName: packageDisplay,
                    pinCount: inferredCount,
                    matchedMarking: entryMarking,
                    status: entry.status
                )
            )
        }

        guard allCandidates.count > 1 else { return nil }
        return MarkingMatchGroup(
            queryMarking: displayMarking ?? trimmed.uppercased(),
            candidates: allCandidates
        )
    }

    private static func isNamed(_ query: String, _ entry: IndexEntry) -> Bool {
        ([entry.name] + entry.aliases).contains { $0.caseInsensitiveCompare(query) == .orderedSame }
    }

    public static func inferPinCount(fromPackageName name: String) -> Int? {
        let upper = name.trimmingCharacters(in: .whitespacesAndNewlines).uppercased()
        guard !upper.isEmpty else { return nil }

        let knownThreePin: Set<String> = [
            "SOT23", "SOT-23", "SOT223", "SOT-223", "SOT-89", "SOT89",
            "TO-220", "TO220", "TO-92", "TO92", "TO-252", "TO-263", "SC-70"
        ]
        if knownThreePin.contains(upper) {
            return 3
        }
        if upper == "TSOT25" || upper == "SOT23-5" || upper == "SOT-23-5" || upper == "TSOT23-5" {
            return 5
        }
        if upper == "TSOT26" || upper == "SOT23-6" || upper == "SOT-23-6" || upper == "TSOT23-6" {
            return 6
        }

        if let dashIndex = upper.lastIndex(of: "-") {
            let tail = String(upper[upper.index(after: dashIndex)...])
            if let value = Int(tail), value >= 1, value <= 2500 {
                return value
            }
        }
        return nil
    }
}
