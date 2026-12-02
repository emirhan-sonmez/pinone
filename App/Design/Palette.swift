import SwiftUI
import PinOneKit

enum Palette {
    static let background = Color.black
    static let surface = Color(red: 0.06, green: 0.06, blue: 0.07)
    static let surfaceElevated = Color(red: 0.10, green: 0.10, blue: 0.12)
    static let border = Color.white.opacity(0.12)
    static let borderStrong = Color.white.opacity(0.24)
    static let neonRed = Color(red: 1.0, green: 42.0 / 255.0, blue: 61.0 / 255.0)
    static let neonRedSoft = Color(red: 1.0, green: 42.0 / 255.0, blue: 61.0 / 255.0).opacity(0.20)
    static let bodyOutline = Color.white
    static let pinStub = Color.white.opacity(0.92)
    static let pinNumber = Color.white.opacity(0.46)
    static let marking = Color.white.opacity(0.32)
    static let primaryText = Color.white
    static let secondaryText = Color.white.opacity(0.65)
    static let tertiaryText = Color.white.opacity(0.42)
    static let warning = Color(red: 1.0, green: 0.72, blue: 0.22)
    static let warningSurface = Color(red: 1.0, green: 0.72, blue: 0.22).opacity(0.12)

    static func pinTypeColor(_ type: PinType) -> Color {
        switch type {
        case .power:
            return neonRed
        case .ground:
            return Color.white.opacity(0.65)
        case .switchNode:
            return Color(red: 1.0, green: 0.62, blue: 0.20)
        case .analog:
            return Color(red: 0.45, green: 0.82, blue: 1.0)
        case .clock:
            return Color(red: 0.76, green: 0.58, blue: 1.0)
        case .input, .output, .io:
            return Color(red: 0.36, green: 0.90, blue: 0.62)
        case .nc:
            return Color.white.opacity(0.35)
        case .thermal:
            return Color(red: 1.0, green: 0.50, blue: 0.35)
        case .other:
            return Color.white.opacity(0.70)
        }
    }
}
