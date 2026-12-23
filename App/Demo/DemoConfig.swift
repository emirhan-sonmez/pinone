import Foundation

enum DemoScreen: String, Sendable {
    case search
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
            readyMarker: sanitizedMarker
        )
    }

    private static func sanitizeMarker(_ raw: String) -> String? {
        let filtered = String(raw.filter { ch in
            ch.isASCII && (ch.isLetter || ch.isNumber || ch == "-" || ch == "_")
        })
        return filtered.isEmpty ? nil : filtered
    }
}
