import SwiftUI

enum AppRoute: Hashable {
    case detail(partId: String, variantId: String?, pinName: String?, scrollTarget: String?)
    case settings
}

struct RootView: View {
    @Bindable var model: AppModel
    @State private var path: [AppRoute] = []
    @State private var didApplyDemoRoute = false

    var body: some View {
        NavigationStack(path: $path) {
            SearchScreen(
                model: model,
                onSelectPart: { partId in
                    path.append(.detail(partId: partId, variantId: nil, pinName: nil, scrollTarget: nil))
                },
                onOpenSettings: {
                    path.append(.settings)
                }
            )
            .navigationDestination(for: AppRoute.self) { route in
                switch route {
                case .detail(let partId, let variantId, let pinName, let scrollTarget):
                    PartDetailScreen(
                        model: model,
                        partId: partId,
                        initialVariantId: variantId,
                        initialPinName: pinName,
                        initialScrollTarget: scrollTarget
                    )
                case .settings:
                    SettingsScreen(model: model)
                }
            }
        }
        .background(Palette.background)
        .task {
            await model.loadIndexIfNeeded()
            applyDemoRouteIfNeeded()
        }
    }

    private func applyDemoRouteIfNeeded() {
        guard model.demoConfig.isDemo, !didApplyDemoRoute else { return }
        didApplyDemoRoute = true
        switch model.demoConfig.screen {
        case .search:
            path = []
        case .detail:
            let targetPart = model.demoConfig.partId ?? model.indexEntries.first?.id ?? "ap3428"
            path = [
                .detail(
                    partId: targetPart,
                    variantId: model.demoConfig.variantId,
                    pinName: model.demoConfig.pinName,
                    scrollTarget: model.demoConfig.scrollTarget
                )
            ]
        case .settings:
            path = [.settings]
        }
    }
}
