import SwiftUI

enum AppRoute: Hashable {
    case detail(
        partId: String,
        variantId: String?,
        pinName: String?,
        scrollTarget: String?,
        findQuery: String?,
        isFullScreen: Bool,
        zoom: Double?
    )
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
                onSelectPart: { partId, variantId, pinName in
                    path.append(
                        .detail(
                            partId: partId,
                            variantId: variantId,
                            pinName: pinName,
                            scrollTarget: nil,
                            findQuery: nil,
                            isFullScreen: false,
                            zoom: nil
                        )
                    )
                },
                onOpenSettings: {
                    path.append(.settings)
                }
            )
            .navigationDestination(for: AppRoute.self) { route in
                switch route {
                case .detail(let partId, let variantId, let pinName, let scrollTarget, let findQuery, let isFullScreen, let zoom):
                    PartDetailScreen(
                        model: model,
                        partId: partId,
                        initialVariantId: variantId,
                        initialPinName: pinName,
                        initialScrollTarget: scrollTarget,
                        initialFindQuery: findQuery,
                        initialFullScreen: isFullScreen,
                        initialZoom: zoom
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
            if model.demoConfig.isDemo && model.demoConfig.screen != .detail {
                try? await Task.sleep(for: .milliseconds(150))
                model.markDemoReady()
            }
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
                    scrollTarget: model.demoConfig.scrollTarget,
                    findQuery: model.demoConfig.findQuery,
                    isFullScreen: model.demoConfig.isFullScreen,
                    zoom: model.demoConfig.zoom
                )
            ]
        case .settings:
            path = [.settings]
        }
    }
}
