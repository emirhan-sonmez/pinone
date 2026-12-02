import SwiftUI

@main
@MainActor
struct PinOneApp: App {
    @State private var model = AppModel()

    var body: some Scene {
        WindowGroup {
            RootView(model: model)
                .preferredColorScheme(.dark)
                .tint(Palette.neonRed)
                .environment(\.locale, Locale(identifier: "en_US"))
        }
    }
}
