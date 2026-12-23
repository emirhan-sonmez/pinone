import Foundation

public extension CategoryCatalog {
    static func categoryCounts(in entries: [IndexEntry]) -> [PartCategory: Int] {
        var counts: [PartCategory: Int] = [:]
        counts.reserveCapacity(PartCategory.allCases.count)
        for entry in entries {
            counts[entry.category, default: 0] += 1
        }
        return counts
    }

    static func groupCounts(in entries: [IndexEntry]) -> [CategoryGroupID: Int] {
        let perCategory = categoryCounts(in: entries)
        var counts: [CategoryGroupID: Int] = [:]
        counts.reserveCapacity(groups.count)
        for group in groups {
            var total = 0
            for category in group.categories {
                total += perCategory[category] ?? 0
            }
            if total > 0 {
                counts[group.id] = total
            }
        }
        return counts
    }

    static func nonEmptyGroups(in entries: [IndexEntry]) -> [CategoryGroupSummary] {
        let perCategory = categoryCounts(in: entries)
        var summaries: [CategoryGroupSummary] = []
        summaries.reserveCapacity(groups.count)
        for group in groups {
            var total = 0
            var active: [PartCategory] = []
            for category in group.categories {
                let count = perCategory[category] ?? 0
                if count > 0 {
                    total += count
                    active.append(category)
                }
            }
            if total > 0 {
                summaries.append(CategoryGroupSummary(group: group, count: total, activeCategories: active))
            }
        }
        return summaries
    }

    static func categorySummaries(
        for groupID: CategoryGroupID,
        in entries: [IndexEntry],
        exampleLimit: Int = 3,
        includeEmpty: Bool = false
    ) -> [CategorySummary] {
        let targetGroup = group(for: groupID)
        let allowed = Set(targetGroup.categories)
        var counts: [PartCategory: Int] = [:]
        var topByCategory: [PartCategory: [IndexEntry]] = [:]

        for entry in entries where allowed.contains(entry.category) {
            counts[entry.category, default: 0] += 1
            guard exampleLimit > 0 else { continue }
            var top = topByCategory[entry.category] ?? []
            insertTopExample(entry, into: &top, limit: exampleLimit)
            topByCategory[entry.category] = top
        }

        var result: [CategorySummary] = []
        result.reserveCapacity(targetGroup.categories.count)
        for category in targetGroup.categories {
            let count = counts[category] ?? 0
            if count == 0 && !includeEmpty {
                continue
            }
            let names = (topByCategory[category] ?? []).map(\.name)
            result.append(CategorySummary(category: category, count: count, examplePartNames: names))
        }
        return result
    }

    static func parts(
        in entries: [IndexEntry],
        category: PartCategory,
        sort: PartSortOrder = .popularity
    ) -> [IndexEntry] {
        var matching: [IndexEntry] = []
        for entry in entries where entry.category == category {
            matching.append(entry)
        }
        sortEntries(&matching, by: sort)
        return matching
    }

    static func filter(
        entries: [IndexEntry],
        query: String = "",
        manufacturer: String? = nil,
        package: String? = nil,
        sort: PartSortOrder = .popularity
    ) -> [IndexEntry] {
        let trimmedQuery = query.trimmingCharacters(in: .whitespacesAndNewlines)
        let queryBytes = lowercasedASCIIBytes(trimmedQuery)
        let normalizedQuery = trimmedQuery.isEmpty ? [] : Array(SearchNormalizer.normalize(trimmedQuery).utf8)

        var filtered: [IndexEntry] = []
        filtered.reserveCapacity(min(entries.count, 256))

        for entry in entries {
            if let manufacturer, entry.manufacturer != manufacturer {
                continue
            }
            if let package, !entry.packages.contains(package) {
                continue
            }
            if !queryBytes.isEmpty && !matchesQuery(entry, queryLowerBytes: queryBytes, normalizedQueryBytes: normalizedQuery) {
                continue
            }
            filtered.append(entry)
        }

        sortEntries(&filtered, by: sort)
        return filtered
    }

    static func manufacturerCounts(
        in entries: [IndexEntry],
        query: String = "",
        package: String? = nil
    ) -> [FacetCount] {
        let trimmedQuery = query.trimmingCharacters(in: .whitespacesAndNewlines)
        let queryBytes = lowercasedASCIIBytes(trimmedQuery)
        let normalizedQuery = trimmedQuery.isEmpty ? [] : Array(SearchNormalizer.normalize(trimmedQuery).utf8)

        var counts: [String: Int] = [:]
        for entry in entries {
            if let package, !entry.packages.contains(package) {
                continue
            }
            if !queryBytes.isEmpty && !matchesQuery(entry, queryLowerBytes: queryBytes, normalizedQueryBytes: normalizedQuery) {
                continue
            }
            counts[entry.manufacturer, default: 0] += 1
        }
        return sortedFacets(from: counts)
    }

    static func packageCounts(
        in entries: [IndexEntry],
        query: String = "",
        manufacturer: String? = nil
    ) -> [FacetCount] {
        let trimmedQuery = query.trimmingCharacters(in: .whitespacesAndNewlines)
        let queryBytes = lowercasedASCIIBytes(trimmedQuery)
        let normalizedQuery = trimmedQuery.isEmpty ? [] : Array(SearchNormalizer.normalize(trimmedQuery).utf8)

        var counts: [String: Int] = [:]
        for entry in entries {
            if let manufacturer, entry.manufacturer != manufacturer {
                continue
            }
            if !queryBytes.isEmpty && !matchesQuery(entry, queryLowerBytes: queryBytes, normalizedQueryBytes: normalizedQuery) {
                continue
            }
            if entry.packages.count == 1 {
                counts[entry.packages[0], default: 0] += 1
            } else if entry.packages.count > 1 {
                var seen: Set<String> = []
                for pkg in entry.packages where seen.insert(pkg).inserted {
                    counts[pkg, default: 0] += 1
                }
            }
        }
        return sortedFacets(from: counts)
    }

    static func sort(_ entries: [IndexEntry], by order: PartSortOrder) -> [IndexEntry] {
        var copy = entries
        sortEntries(&copy, by: order)
        return copy
    }

    private static func insertTopExample(_ entry: IndexEntry, into top: inout [IndexEntry], limit: Int) {
        var insertIndex = top.count
        for idx in 0..<top.count {
            let current = top[idx]
            let isBetter: Bool
            if entry.popularity != current.popularity {
                isBetter = entry.popularity > current.popularity
            } else {
                let cmp = compareNatural(entry.name, current.name)
                isBetter = cmp != 0 ? cmp < 0 : entry.id < current.id
            }
            if isBetter {
                insertIndex = idx
                break
            }
        }
        if insertIndex < limit {
            top.insert(entry, at: insertIndex)
            if top.count > limit {
                top.removeLast()
            }
        }
    }

    private static func sortedFacets(from counts: [String: Int]) -> [FacetCount] {
        counts
            .map { FacetCount(value: $0.key, count: $0.value) }
            .sorted { lhs, rhs in
                if lhs.count != rhs.count {
                    return lhs.count > rhs.count
                }
                return compareNatural(lhs.value, rhs.value) < 0
            }
    }
}
