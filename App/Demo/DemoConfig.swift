import Foundation
import PinOneKit

enum DemoScreen: String, Sendable {
    case search
    case explore
    case group
    case category
    case detail
    case settings
    case pdfcard
}

struct DemoConfig: Sendable, Equatable {
    let isDemo: Bool
    let screen: DemoScreen
    let query: String?
    let partId: String?
    let variantId: String?
    let pinName: String?
    let scrollTarget: String?
    let findQuery: String?
    let isFullScreen: Bool
    let zoom: Double?
    let datasheetPage: Int?
    let openComparisonSheet: Bool
    let demoMarking: String?
    let groupId: CategoryGroupID?
    let categoryId: PartCategory?
    let manufacturer: String?
    let package: String?
    let sort: PartSortOrder?
    let readyMarker: String?

    static func parse(arguments: [String] = ProcessInfo.processInfo.arguments) -> DemoConfig {
        let isDemo = arguments.contains("-demo")
        guard isDemo else {
            return DemoConfig(
                isDemo: false,
                screen: .search,
                query: nil,
                partId: nil,
                variantId: nil,
                pinName: nil,
                scrollTarget: nil,
                findQuery: nil,
                isFullScreen: false,
                zoom: nil,
                datasheetPage: nil,
                openComparisonSheet: false,
                demoMarking: nil,
                groupId: nil,
                categoryId: nil,
                manufacturer: nil,
                package: nil,
                sort: nil,
                readyMarker: nil
            )
        }

        func value(after flag: String) -> String? {
            guard let idx = arguments.firstIndex(of: flag), idx + 1 < arguments.count else {
                return nil
            }
            return arguments[idx + 1]
        }

        let rawMarker = value(after: "-ready-marker")
        let sanitizedMarker = rawMarker.flatMap { sanitizeMarker($0) }
        let zoomValue = value(after: "-zoom").flatMap(Double.init)
        let rawPage = value(after: "-page").flatMap(Int.init)
        let validPage = (rawPage ?? 0) >= 1 ? rawPage : nil

        let screen = value(after: "-screen").flatMap(DemoScreen.init(rawValue:)) ?? .search
        let groupId = value(after: "-group").flatMap(CategoryGroupID.init(rawValue:))
        let categoryId = value(after: "-category").flatMap(PartCategory.init(rawValue:))
        let sort = value(after: "-sort").flatMap(PartSortOrder.init(rawValue:))

        return DemoConfig(
            isDemo: true,
            screen: screen,
            query: value(after: "-query"),
            partId: value(after: "-part"),
            variantId: value(after: "-variant"),
            pinName: value(after: "-pin"),
            scrollTarget: value(after: "-scroll"),
            findQuery: value(after: "-find"),
            isFullScreen: arguments.contains("-fullscreen"),
            zoom: zoomValue,
            datasheetPage: validPage,
            openComparisonSheet: arguments.contains("-compare"),
            demoMarking: value(after: "-demo-marking"),
            groupId: groupId,
            categoryId: categoryId,
            manufacturer: value(after: "-manufacturer"),
            package: value(after: "-package"),
            sort: sort,
            readyMarker: sanitizedMarker
        )
    }

    static func applyMarkingOverride(
        _ marking: String,
        entries: inout [IndexEntry],
        parts: inout [String: PartRecord]
    ) {
        let targets: [(partId: String, variantId: String)] = [
            ("lp5907", "sot23-5"),
            ("lm317", "sot223")
        ]

        for target in targets {
            if let idx = entries.firstIndex(where: { $0.id == target.partId }) {
                let existing = entries[idx]
                if !existing.markings.contains(where: { $0.caseInsensitiveCompare(marking) == .orderedSame }) {
                    entries[idx] = IndexEntry(
                        id: existing.id,
                        name: existing.name,
                        manufacturer: existing.manufacturer,
                        category: existing.category,
                        summary: existing.summary,
                        aliases: existing.aliases,
                        markings: existing.markings + [marking],
                        packages: existing.packages,
                        popularity: existing.popularity,
                        status: existing.status,
                        rev: existing.rev
                    )
                }
            }

            if let record = parts[target.partId] {
                let updatedVariants = record.variants.map { variant -> PartVariant in
                    guard variant.id == target.variantId else { return variant }
                    let current = variant.marking ?? []
                    if current.contains(where: { $0.caseInsensitiveCompare(marking) == .orderedSame }) {
                        return variant
                    }
                    return PartVariant(
                        id: variant.id,
                        label: variant.label,
                        orderable: variant.orderable,
                        marking: current + [marking],
                        note: variant.note,
                        page: variant.page,
                        package: variant.package,
                        pins: variant.pins
                    )
                }
                parts[target.partId] = PartRecord(
                    schema: record.schema,
                    id: record.id,
                    name: record.name,
                    manufacturer: record.manufacturer,
                    category: record.category,
                    summary: record.summary,
                    aliases: record.aliases,
                    popularity: record.popularity,
                    datasheet: record.datasheet,
                    pins: record.pins,
                    variants: updatedVariants,
                    specs: record.specs,
                    calculators: record.calculators,
                    provenance: record.provenance
                )
            }
        }
    }

    private static func sanitizeMarker(_ raw: String) -> String? {
        let filtered = String(raw.filter { ch in
            ch.isASCII && (ch.isLetter || ch.isNumber || ch == "-" || ch == "_")
        })
        return filtered.isEmpty ? nil : filtered
    }
}
