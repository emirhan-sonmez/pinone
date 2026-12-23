import SwiftUI
import UIKit
import PinOneKit

private enum DetailLoadState {
    case loading
    case loaded(PartRecord)
    case notFound
    case failed
}

struct PartDetailScreen: View {
    let model: AppModel
    let partId: String
    let initialVariantId: String?
    let initialPinName: String?
    let initialScrollTarget: String?
    let initialFindQuery: String?
    let initialFullScreen: Bool
    let initialZoom: Double?
    let initialOpenComparison: Bool
    let onSelectCategory: (PartCategory) -> Void

    @AppStorage("datasheetOpenMode") private var datasheetModeRaw: String = DatasheetOpenMode.inApp.rawValue
    @Environment(\.openURL) private var openURL
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    @State private var loadState: DetailLoadState
    @State private var selectedVariantId: String?
    @State private var selectedPinName: String?
    @State private var pinSearchQuery: String = ""
    @State private var datasheetSheetURL: IdentifiableURL?
    @State private var showProvenanceSheet = false
    @State private var showComparisonSheet = false
    @State private var showFullScreenPinout = false
    @State private var copiedAddressNotice = false
    @State private var toastMessage: String?
    @State private var toastTask: Task<Void, Never>?
    @State private var didApplyInitialState = false

    init(
        model: AppModel,
        partId: String,
        initialVariantId: String? = nil,
        initialPinName: String? = nil,
        initialScrollTarget: String? = nil,
        initialFindQuery: String? = nil,
        initialFullScreen: Bool = false,
        initialZoom: Double? = nil,
        initialOpenComparison: Bool = false,
        onSelectCategory: @escaping (PartCategory) -> Void = { _ in }
    ) {
        self.model = model
        self.partId = partId
        self.initialVariantId = initialVariantId
        self.initialPinName = initialPinName
        self.initialScrollTarget = initialScrollTarget
        self.initialFindQuery = initialFindQuery
        self.initialFullScreen = initialFullScreen
        self.initialZoom = initialZoom
        self.initialOpenComparison = initialOpenComparison
        self.onSelectCategory = onSelectCategory

        let cachedPart = model.loadedParts[partId]
        self._loadState = State(initialValue: cachedPart.map(DetailLoadState.loaded) ?? .loading)
        let resolvedVariantId: String?
        if let cachedPart {
            if let initialVariantId, cachedPart.variants.contains(where: { $0.id == initialVariantId }) {
                resolvedVariantId = initialVariantId
            } else {
                resolvedVariantId = cachedPart.variants.first?.id
            }
        } else {
            resolvedVariantId = initialVariantId
        }
        self._selectedVariantId = State(initialValue: resolvedVariantId)
        self._selectedPinName = State(initialValue: initialPinName)
    }

    private var loadedPart: PartRecord? {
        if case .loaded(let record) = loadState {
            return record
        }
        return nil
    }

    private var activeVariant: PartVariant? {
        guard let part = loadedPart else { return nil }
        if let selectedVariantId, let match = part.variants.first(where: { $0.id == selectedVariantId }) {
            return match
        }
        return part.variants.first
    }

    private var appVersion: String {
        let short = Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "0.1"
        let build = Bundle.main.infoDictionary?["CFBundleVersion"] as? String ?? "1"
        return "\(short) (\(build))"
    }

    var body: some View {
        ZStack(alignment: .bottom) {
            Palette.background.ignoresSafeArea()

            switch loadState {
            case .loaded(let part):
                if let variant = activeVariant {
                    detailScrollView(part: part, variant: variant)
                } else {
                    PartNotFoundView(partId: partId)
                }
            case .loading:
                ProgressView()
                    .tint(Palette.neonRed)
            case .notFound:
                PartNotFoundView(partId: partId)
            case .failed:
                PartLoadFailedView {
                    Task {
                        await loadData()
                    }
                }
            }

            if let toastMessage {
                DetailToastPill(message: toastMessage)
            }
        }
        .navigationBarTitleDisplayMode(.inline)
        .toolbarBackground(Palette.background, for: .navigationBar)
        .toolbar {
            ToolbarItemGroup(placement: .topBarTrailing) {
                if let part = loadedPart, let variant = activeVariant {
                    let effectivePage = model.effectiveDatasheetPage(for: variant)

                    Menu {
                        ShareLink(
                            item: PinoutShareItem(part: part, variant: variant),
                            preview: SharePreview("\(part.name) (\(variant.package.name))")
                        ) {
                            Label("Share PNG image", systemImage: "photo")
                        }

                        ShareLink(
                            item: PinoutPDFShareItem(
                                part: part,
                                variant: variant,
                                datasheetPage: effectivePage,
                                dataVersion: model.currentDataVersion
                            ),
                            preview: SharePreview("\(part.name) (\(variant.package.name)).pdf")
                        ) {
                            Label("Share PDF card", systemImage: "doc.richtext")
                        }
                    } label: {
                        Image(systemName: "square.and.arrow.up")
                            .foregroundStyle(Palette.primaryText)
                    }
                    .accessibilityLabel("Share pinout")

                    Button {
                        openDatasheet(part: part, variant: variant)
                    } label: {
                        Image(systemName: "doc.text")
                            .foregroundStyle(Palette.primaryText)
                    }
                    .accessibilityLabel("Open datasheet")

                    Button {
                        model.toggleFavorite(id: part.id)
                    } label: {
                        Image(systemName: model.isFavorite(id: part.id) ? "star.fill" : "star")
                            .foregroundStyle(model.isFavorite(id: part.id) ? Palette.neonRed : Palette.primaryText)
                    }
                    .accessibilityLabel(model.isFavorite(id: part.id) ? "Remove from favorites" : "Add to favorites")
                }
            }
        }
        .sheet(item: $datasheetSheetURL) { item in
            SafariViewer(url: item.url)
                .ignoresSafeArea()
        }
        .sheet(isPresented: $showProvenanceSheet) {
            ProvenanceInfoSheet()
        }
        .sheet(isPresented: $showComparisonSheet) {
            if let part = loadedPart, let variant = activeVariant {
                let comparisons = samePinCountComparisons(part: part, variant: variant)
                if !comparisons.isEmpty {
                    VariantComparisonSheet(
                        part: part,
                        selectedVariant: variant,
                        comparisons: comparisons
                    )
                }
            }
        }
        .fullScreenCover(isPresented: $showFullScreenPinout) {
            if let part = loadedPart, let variant = activeVariant {
                let match = currentPinMatch(part: part, variant: variant)
                FullScreenPinoutView(
                    part: part,
                    variant: variant,
                    selectedPinName: $selectedPinName,
                    highlightedPinNumbers: match?.matchedPinNumbers,
                    highlightExposedPad: match?.matchesExposedPad ?? false,
                    initialZoom: CGFloat(initialZoom ?? 1.0),
                    onReady: initialFullScreen && model.demoConfig.isDemo ? { model.markDemoReady() } : nil
                )
            }
        }
        .task(id: partId) {
            await loadData()
        }
    }

    private func detailScrollView(part: PartRecord, variant: PartVariant) -> some View {
        let supportsFindPin = variant.package.count >= 16 || variant.pins.count >= 16
        let pinMatch = supportsFindPin ? currentPinMatch(part: part, variant: variant) : nil

        return ScrollViewReader { scrollProxy in
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    PartDetailHeader(part: part, onSelectCategory: onSelectCategory)

                    if part.variants.count > 1 {
                        VariantChipsBar(variants: part.variants, activeVariant: variant) { selected in
                            switchVariant(to: selected, in: part)
                        }
                    }

                    PartMarkingLine(part: part, variant: variant)

                    if supportsFindPin {
                        PinFindBar(
                            query: $pinSearchQuery,
                            matchCount: pinMatch?.matchCount,
                            onClear: {
                                pinSearchQuery = ""
                            }
                        )
                        .onChange(of: pinSearchQuery) { _, newValue in
                            applyPinFilterSelection(query: newValue, part: part, variant: variant)
                        }
                    }

                    DetailPinoutCard(
                        part: part,
                        variant: variant,
                        selectedPinName: selectedPinName,
                        pinMatch: pinMatch,
                        onSelectPin: { name in
                            selectedPinName = name
                        },
                        onExpand: {
                            showFullScreenPinout = true
                        },
                        onCopyPinList: {
                            UIPasteboard.general.string = PinListExporter.tsv(variant: variant, pinDefinitions: part.pins)
                            showToast("Copied pin list")
                        }
                    )

                    ProvenanceStatusBanner(status: part.provenance.status) {
                        showProvenanceSheet = true
                    }

                    SelectedPinCard(part: part, variant: variant, selectedPinName: selectedPinName)

                    variantTrapAndNoteSection(part: part, variant: variant)

                    if !part.specs.isEmpty {
                        PartSpecsGrid(specs: part.specs)
                    }

                    if let calculators = part.calculators, !calculators.isEmpty {
                        CalculatorSection(calculators: calculators)
                            .id("calculator")
                    }

                    DatasheetActionButton(
                        datasheet: part.datasheet,
                        page: model.effectiveDatasheetPage(for: variant)
                    ) {
                        openDatasheet(part: part, variant: variant)
                    }
                    .id("datasheet-source")

                    ReportProblemButton(copiedAddressNotice: copiedAddressNotice) {
                        reportProblem(part: part, variant: variant)
                    }
                }
                .padding(.horizontal, 16)
                .padding(.top, 8)
                .padding(.bottom, 32)
            }
            .scrollDismissesKeyboard(.interactively)
            .task(id: "\(part.id)-\(initialScrollTarget ?? "")") {
                guard let target = initialScrollTarget, !target.isEmpty else { return }
                try? await Task.sleep(for: .milliseconds(300))
                if reduceMotion {
                    scrollProxy.scrollTo(target, anchor: .top)
                } else {
                    withAnimation(.easeOut(duration: 0.2)) {
                        scrollProxy.scrollTo(target, anchor: .top)
                    }
                }
                if model.demoConfig.isDemo && !initialFullScreen {
                    try? await Task.sleep(for: .milliseconds(250))
                    model.markDemoReady()
                }
            }
        }
    }

    private func loadData() async {
        if loadedPart == nil {
            loadState = .loading
        }
        switch await model.loadPartResult(id: partId) {
        case .loaded(let loaded):
            loadState = .loaded(loaded)
            model.recordRecent(id: loaded.id)
            if !didApplyInitialState {
                didApplyInitialState = true
                let variant: PartVariant?
                if let initialVariantId, let match = loaded.variants.first(where: { $0.id == initialVariantId }) {
                    variant = match
                    selectedVariantId = match.id
                } else {
                    variant = loaded.variants.first
                    selectedVariantId = variant?.id
                }
                if let initialPinName {
                    selectedPinName = initialPinName
                }
                if let initialFindQuery, !initialFindQuery.isEmpty, let variant {
                    pinSearchQuery = initialFindQuery
                    applyPinFilterSelection(query: initialFindQuery, part: loaded, variant: variant)
                }
                if initialFullScreen {
                    showFullScreenPinout = true
                }
                if initialOpenComparison, let variant, !samePinCountComparisons(part: loaded, variant: variant).isEmpty {
                    showComparisonSheet = true
                }
            }
        case .notFound:
            loadState = .notFound
        case .failed:
            loadState = .failed
        }

        if model.demoConfig.isDemo {
            let waitsForScroll = !(initialScrollTarget ?? "").isEmpty && loadedPart != nil
            let waitsForFullScreen = initialFullScreen && loadedPart != nil
            if !waitsForScroll && !waitsForFullScreen {
                try? await Task.sleep(for: .milliseconds(initialOpenComparison ? 350 : 150))
                model.markDemoReady()
            }
        }
    }

    private func switchVariant(to variant: PartVariant, in part: PartRecord) {
        selectedVariantId = variant.id
        if let currentPin = selectedPinName {
            let existsInPins = variant.pins.contains { $0.name == currentPin }
            let existsAsPad = variant.package.exposedPad == currentPin
            if !existsInPins && !existsAsPad {
                selectedPinName = nil
            }
        }
        if variant.package.count < 16 && variant.pins.count < 16 {
            pinSearchQuery = ""
        } else if !pinSearchQuery.isEmpty {
            applyPinFilterSelection(query: pinSearchQuery, part: part, variant: variant)
        }
    }

    private func currentPinMatch(part: PartRecord, variant: PartVariant) -> PinMatchResult? {
        PinMatcher.match(query: pinSearchQuery, variant: variant, pinDefinitions: part.pins)
    }

    private func applyPinFilterSelection(query: String, part: PartRecord, variant: PartVariant) {
        if let match = PinMatcher.match(query: query, variant: variant, pinDefinitions: part.pins),
           let singleName = match.singleMatchedPinName {
            selectedPinName = singleName
        }
    }

    @ViewBuilder
    private func variantTrapAndNoteSection(part: PartRecord, variant: PartVariant) -> some View {
        let comparisons = samePinCountComparisons(part: part, variant: variant)
        let trimmedNote = variant.note?.trimmingCharacters(in: .whitespacesAndNewlines)
        let hasNote = !(trimmedNote ?? "").isEmpty
        let noteCoversTrap = VariantComparator.noteDescribesPinOrderDifference(trimmedNote)

        if let firstComparison = comparisons.first {
            if hasNote, let note = trimmedNote, noteCoversTrap {
                PackageTrapBanner(message: note) {
                    showComparisonSheet = true
                }
                .id("package-trap")
            } else {
                PackageTrapBanner(message: VariantComparator.warningSummary(for: firstComparison)) {
                    showComparisonSheet = true
                }
                .id("package-trap")

                if hasNote, let note = trimmedNote {
                    VariantWarningBanner(note: note)
                }
            }
        } else if hasNote, let note = trimmedNote {
            VariantWarningBanner(note: note)
        }
    }

    private func samePinCountComparisons(part: PartRecord, variant: PartVariant) -> [VariantPinComparison] {
        VariantComparator.compare(selectedVariantId: variant.id, in: part).filter(\.samePinCount)
    }

    private func openDatasheet(part: PartRecord, variant: PartVariant) {
        let page = model.effectiveDatasheetPage(for: variant)
        guard let url = DatasheetLink.url(from: part.datasheet.url, page: page) else { return }
        let mode = DatasheetOpenMode(rawValue: datasheetModeRaw) ?? .inApp
        switch mode {
        case .inApp:
            datasheetSheetURL = IdentifiableURL(url: url)
        case .defaultBrowser:
            openURL(url)
        }
    }

    private func reportProblem(part: PartRecord, variant: PartVariant) {
        let dataVersion = model.dataStatus?.version ?? (model.store.isLocalBundled ? "bundled" : nil)
        let partRev = model.entriesById[part.id]?.rev ?? part.datasheet.rev
        let selectedPinDetail: String? = selectedPinName.map { pinName in
            let nums = variant.pins.filter { $0.name == pinName }.map(\.n)
            let isPad = variant.package.exposedPad == pinName
            let badge = SelectedPinCard.formatPinBadge(numbers: nums, includesPad: isPad)
            return "\(pinName) (\(badge))"
        }

        guard let mailto = PinReport.mailtoURL(
            partId: part.id,
            variantId: variant.id,
            appVersion: appVersion,
            dataVersion: dataVersion,
            partRev: partRev,
            selectedPin: selectedPinDetail
        ) else {
            fallbackCopyReportAddress()
            return
        }

        Task {
            let opened = await UIApplication.shared.open(mailto)
            if !opened {
                fallbackCopyReportAddress()
            }
        }
    }

    private func fallbackCopyReportAddress() {
        UIPasteboard.general.string = PinReport.recipient
        copiedAddressNotice = true
        showToast("Copied \(PinReport.recipient)")
    }

    private func showToast(_ message: String) {
        toastTask?.cancel()
        if reduceMotion {
            toastMessage = message
        } else {
            withAnimation(.easeOut(duration: 0.18)) {
                toastMessage = message
            }
        }
        toastTask = Task {
            try? await Task.sleep(for: .seconds(2.5))
            guard !Task.isCancelled else { return }
            if reduceMotion {
                toastMessage = nil
            } else {
                withAnimation(.easeOut(duration: 0.18)) {
                    toastMessage = nil
                }
            }
        }
    }
}

private struct IdentifiableURL: Identifiable {
    let id = UUID()
    let url: URL
}
