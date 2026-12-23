import SwiftUI
import PinOneKit

enum AppRoute: Hashable {
    case categoryGroup(CategoryGroupID)
    case category(
        PartCategory,
        filterQuery: String?,
        manufacturer: String?,
        package: String?,
        sort: PartSortOrder
    )
    case detail(
        partId: String,
        variantId: String?,
        pinName: String?,
        scrollTarget: String?,
        findQuery: String?,
        isFullScreen: Bool,
        zoom: Double?,
        openComparison: Bool
    )
    case settings
    case pdfCard(partId: String, variantId: String?)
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
                    openDetail(partId: partId, variantId: variantId, pinName: pinName)
                },
                onSelectGroup: { summary in
                    if let direct = summary.directCategory {
                        openCategory(direct)
                    } else {
                        path.append(.categoryGroup(summary.group.id))
                    }
                },
                onOpenSettings: {
                    path.append(.settings)
                }
            )
            .navigationDestination(for: AppRoute.self) { route in
                switch route {
                case .categoryGroup(let groupID):
                    CategoryGroupScreen(model: model, groupID: groupID) { category in
                        openCategory(category)
                    }
                case .category(let category, let filterQuery, let manufacturer, let package, let sort):
                    CategoryPartListScreen(
                        model: model,
                        category: category,
                        initialQuery: filterQuery,
                        initialManufacturer: manufacturer,
                        initialPackage: package,
                        initialSort: sort
                    ) { partId in
                        openDetail(partId: partId, variantId: nil, pinName: nil)
                    }
                case .detail(let partId, let variantId, let pinName, let scrollTarget, let findQuery, let isFullScreen, let zoom, let openComparison):
                    PartDetailScreen(
                        model: model,
                        partId: partId,
                        initialVariantId: variantId,
                        initialPinName: pinName,
                        initialScrollTarget: scrollTarget,
                        initialFindQuery: findQuery,
                        initialFullScreen: isFullScreen,
                        initialZoom: zoom,
                        initialOpenComparison: openComparison,
                        onSelectCategory: { category in
                            openCategory(category)
                        }
                    )
                case .settings:
                    SettingsScreen(model: model)
                case .pdfCard(let partId, let variantId):
                    DemoPDFCardPreviewScreen(model: model, partId: partId, variantId: variantId)
                }
            }
        }
        .background(Palette.background)
        .task {
            await model.loadIndexIfNeeded()
            applyDemoRouteIfNeeded()
            if model.demoConfig.isDemo && model.demoConfig.screen != .detail && model.demoConfig.screen != .pdfcard {
                try? await Task.sleep(for: .milliseconds(150))
                model.markDemoReady()
            }
        }
    }

    private func openCategory(_ category: PartCategory) {
        path.append(.category(category, filterQuery: nil, manufacturer: nil, package: nil, sort: .popularity))
    }

    private func openDetail(partId: String, variantId: String?, pinName: String?) {
        path.append(
            .detail(
                partId: partId,
                variantId: variantId,
                pinName: pinName,
                scrollTarget: nil,
                findQuery: nil,
                isFullScreen: false,
                zoom: nil,
                openComparison: false
            )
        )
    }

    private func applyDemoRouteIfNeeded() {
        guard model.demoConfig.isDemo, !didApplyDemoRoute else { return }
        didApplyDemoRoute = true
        switch model.demoConfig.screen {
        case .search, .explore:
            path = []
        case .group:
            let groupID = model.demoConfig.groupId ?? .powerSupply
            path = [.categoryGroup(groupID)]
        case .category:
            let category = model.demoConfig.categoryId ?? .ldo
            path = [
                .category(
                    category,
                    filterQuery: model.demoConfig.query,
                    manufacturer: model.demoConfig.manufacturer,
                    package: model.demoConfig.package,
                    sort: model.demoConfig.sort ?? .popularity
                )
            ]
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
                    zoom: model.demoConfig.zoom,
                    openComparison: model.demoConfig.openComparisonSheet
                )
            ]
        case .settings:
            path = [.settings]
        case .pdfcard:
            let targetPart = model.demoConfig.partId ?? model.indexEntries.first?.id ?? "ap3428"
            path = [.pdfCard(partId: targetPart, variantId: model.demoConfig.variantId)]
        }
    }
}
