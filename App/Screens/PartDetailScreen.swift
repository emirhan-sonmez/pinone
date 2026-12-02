import SwiftUI
import PinOneKit

struct PartDetailScreen: View {
    let model: AppModel
    let partId: String
    let initialVariantId: String?
    let initialPinName: String?
    let initialScrollTarget: String?

    @AppStorage("datasheetOpenMode") private var datasheetModeRaw: String = DatasheetOpenMode.inApp.rawValue
    @Environment(\.openURL) private var openURL

    @State private var part: PartRecord?
    @State private var selectedVariantId: String?
    @State private var selectedPinName: String?
    @State private var datasheetSheetURL: IdentifiableURL?
    @State private var didApplyInitialState = false
    @State private var isLoading = true

    init(
        model: AppModel,
        partId: String,
        initialVariantId: String? = nil,
        initialPinName: String? = nil,
        initialScrollTarget: String? = nil
    ) {
        self.model = model
        self.partId = partId
        self.initialVariantId = initialVariantId
        self.initialPinName = initialPinName
        self.initialScrollTarget = initialScrollTarget
        let cachedPart = model.loadedParts[partId]
        self._part = State(initialValue: cachedPart)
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
        self._isLoading = State(initialValue: cachedPart == nil)
    }

    private var activeVariant: PartVariant? {
        guard let part else { return nil }
        if let selectedVariantId, let match = part.variants.first(where: { $0.id == selectedVariantId }) {
            return match
        }
        return part.variants.first
    }

    var body: some View {
        ZStack {
            Palette.background.ignoresSafeArea()

            if let part, let variant = activeVariant {
                ScrollViewReader { scrollProxy in
                    ScrollView {
                        VStack(alignment: .leading, spacing: 18) {
                            headerBlock(part: part)

                            if part.variants.count > 1 {
                                variantChips(part: part, active: variant)
                            }

                            partNumberAndMarkingLine(part: part, variant: variant)

                            pinoutSection(part: part, variant: variant)

                            selectedPinCard(part: part, variant: variant)

                            if let note = variant.note, !note.isEmpty {
                                variantWarningLine(note)
                            }

                            if !part.specs.isEmpty {
                                specsGrid(part.specs)
                            }

                            if let calculators = part.calculators, !calculators.isEmpty {
                                CalculatorSection(calculators: calculators)
                                    .id("calculator")
                            }

                            datasheetButton(part.datasheet)
                        }
                        .padding(.horizontal, 16)
                        .padding(.top, 8)
                        .padding(.bottom, 32)
                    }
                    .task(id: "\(part.id)-\(initialScrollTarget ?? "")") {
                        guard let target = initialScrollTarget, !target.isEmpty else { return }
                        try? await Task.sleep(for: .milliseconds(300))
                        withAnimation(.easeOut(duration: 0.2)) {
                            scrollProxy.scrollTo(target, anchor: .top)
                        }
                        if model.demoConfig.isDemo {
                            try? await Task.sleep(for: .milliseconds(250))
                            model.markDemoReady()
                        }
                    }
                }
            } else if isLoading {
                ProgressView()
                    .tint(Palette.neonRed)
            } else {
                ContentUnavailableView(
                    "Part Not Found",
                    systemImage: "cpu",
                    description: Text("Could not load details for \(partId).")
                )
            }
        }
        .navigationBarTitleDisplayMode(.inline)
        .toolbarBackground(Palette.background, for: .navigationBar)
        .toolbar {
            ToolbarItemGroup(placement: .topBarTrailing) {
                if let part {
                    Button {
                        openDatasheet(part.datasheet)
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
        .task(id: partId) {
            await loadData()
        }
    }

    private func loadData() async {
        if part == nil {
            isLoading = true
        }
        if let loaded = await model.loadPart(id: partId) {
            self.part = loaded
            model.recordRecent(id: loaded.id)
            if !didApplyInitialState {
                didApplyInitialState = true
                if let initialVariantId, loaded.variants.contains(where: { $0.id == initialVariantId }) {
                    selectedVariantId = initialVariantId
                } else {
                    selectedVariantId = loaded.variants.first?.id
                }
                if let initialPinName {
                    selectedPinName = initialPinName
                }
            }
        }
        isLoading = false
        if model.demoConfig.isDemo {
            let hasScrollTarget = !(initialScrollTarget ?? "").isEmpty && part != nil
            if !hasScrollTarget {
                try? await Task.sleep(for: .milliseconds(150))
                model.markDemoReady()
            }
        }
    }

    @ViewBuilder
    private func headerBlock(part: PartRecord) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                Text(part.name)
                    .font(.largeTitle.weight(.bold))
                    .foregroundStyle(Palette.primaryText)
                Spacer()
                Text(part.manufacturer)
                    .font(.caption.weight(.medium))
                    .foregroundStyle(Palette.secondaryText)
                    .lineLimit(1)
            }
            Text(part.summary)
                .font(.subheadline)
                .foregroundStyle(Palette.secondaryText)
        }
    }

    @ViewBuilder
    private func variantChips(part: PartRecord, active: PartVariant) -> some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                ForEach(part.variants) { variant in
                    let isSelected = variant.id == active.id
                    Button {
                        switchVariant(to: variant)
                    } label: {
                        Text(variant.label)
                            .font(.system(.caption, design: .monospaced).weight(isSelected ? .bold : .medium))
                            .foregroundStyle(isSelected ? Palette.primaryText : Palette.secondaryText)
                            .padding(.horizontal, 12)
                            .padding(.vertical, 7)
                            .background(isSelected ? Palette.neonRedSoft : Palette.surface)
                            .clipShape(Capsule())
                            .overlay(
                                Capsule()
                                    .stroke(isSelected ? Palette.neonRed : Palette.border, lineWidth: 1)
                            )
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }

    private func switchVariant(to variant: PartVariant) {
        selectedVariantId = variant.id
        if let currentPin = selectedPinName {
            let existsInPins = variant.pins.contains { $0.name == currentPin }
            let existsAsPad = variant.package.exposedPad == currentPin
            if !existsInPins && !existsAsPad {
                selectedPinName = nil
            }
        }
    }

    @ViewBuilder
    private func partNumberAndMarkingLine(part: PartRecord, variant: PartVariant) -> some View {
        let orderableText = variant.orderable?.first ?? part.name
        let markingsText = (variant.marking ?? []).joined(separator: ", ")
        HStack(spacing: 10) {
            Text(orderableText)
                .font(.system(.caption, design: .monospaced).weight(.medium))
                .foregroundStyle(Palette.secondaryText)
                .lineLimit(1)

            if !markingsText.isEmpty {
                Text("•")
                    .foregroundStyle(Palette.tertiaryText)
                HStack(spacing: 4) {
                    Text("Marking")
                        .font(.caption)
                        .foregroundStyle(Palette.tertiaryText)
                    Text(markingsText)
                        .font(.system(.caption, design: .monospaced).weight(.semibold))
                        .foregroundStyle(Palette.primaryText)
                        .lineLimit(1)
                }
            }
            Spacer()
        }
    }

    @ViewBuilder
    private func pinoutSection(part: PartRecord, variant: PartVariant) -> some View {
        let height = idealCanvasHeight(for: variant)
        PinoutCanvas(
            variant: variant,
            partName: part.name,
            pinDefinitions: part.pins,
            style: .detail,
            selectedPinName: selectedPinName,
            onSelectPin: { name in
                selectedPinName = name
            }
        )
        .frame(maxWidth: .infinity)
        .frame(height: height)
        .padding(.vertical, 10)
        .padding(.horizontal, 4)
        .background(Palette.background)
        .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .stroke(Palette.border, lineWidth: 1)
        )
    }

    private func idealCanvasHeight(for variant: PartVariant) -> CGFloat {
        switch variant.package.family {
        case .quad:
            return variant.package.count >= 40 ? 370 : 340
        case .dual:
            let rows = (variant.package.count + 1) / 2
            return min(440, max(210, CGFloat(rows) * 28 + 56))
        case .sot:
            return 230
        case .single:
            return 240
        case .grid:
            return 250
        }
    }

    @ViewBuilder
    private func selectedPinCard(part: PartRecord, variant: PartVariant) -> some View {
        if let pinName = selectedPinName, let info = part.pins[pinName] {
            let matchingNumbers = variant.pins.filter { $0.name == pinName }.map(\.n)
            let isPad = variant.package.exposedPad == pinName
            let badgeText = formatPinBadge(numbers: matchingNumbers, includesPad: isPad)

            VStack(alignment: .leading, spacing: 8) {
                HStack(spacing: 8) {
                    Text(badgeText)
                        .font(.system(.caption, design: .monospaced).weight(.bold))
                        .foregroundStyle(Palette.primaryText)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 3)
                        .background(Palette.surfaceElevated)
                        .clipShape(RoundedRectangle(cornerRadius: 6, style: .continuous))

                    Text(pinName)
                        .font(.system(.headline, design: .monospaced).weight(.bold))
                        .foregroundStyle(Palette.neonRed)

                    Spacer()

                    Text(info.type.rawValue.uppercased())
                        .font(.system(.caption2, design: .monospaced).weight(.semibold))
                        .foregroundStyle(Palette.pinTypeColor(info.type))
                        .padding(.horizontal, 8)
                        .padding(.vertical, 3)
                        .background(Palette.pinTypeColor(info.type).opacity(0.14))
                        .clipShape(Capsule())
                }

                Text(info.desc)
                    .font(.subheadline)
                    .foregroundStyle(Palette.primaryText.opacity(0.92))
                    .fixedSize(horizontal: false, vertical: true)
            }
            .padding(14)
            .background(Palette.surface)
            .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .stroke(Palette.neonRed.opacity(0.45), lineWidth: 1)
            )
        } else {
            HStack(spacing: 8) {
                Image(systemName: "hand.tap")
                    .font(.caption)
                    .foregroundStyle(Palette.secondaryText)
                Text("Tap any pin to inspect its type and function.")
                    .font(.footnote)
                    .foregroundStyle(Palette.secondaryText)
                Spacer()
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 12)
            .background(Palette.surface)
            .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .stroke(Palette.border, lineWidth: 1)
            )
        }
    }

    private func formatPinBadge(numbers: [String], includesPad: Bool) -> String {
        var tokens = numbers.map { "PIN \($0)" }
        if includesPad {
            tokens.append("TAB")
        }
        return tokens.isEmpty ? "PIN" : tokens.joined(separator: " / ")
    }

    @ViewBuilder
    private func variantWarningLine(_ note: String) -> some View {
        HStack(alignment: .top, spacing: 10) {
            Image(systemName: "exclamationmark.triangle.fill")
                .font(.subheadline)
                .foregroundStyle(Palette.warning)
                .padding(.top, 1)
            Text(note)
                .font(.footnote)
                .foregroundStyle(Palette.warning)
                .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 0)
        }
        .padding(12)
        .background(Palette.warningSurface)
        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .stroke(Palette.warning.opacity(0.35), lineWidth: 1)
        )
    }

    @ViewBuilder
    private func specsGrid(_ specs: [PartSpec]) -> some View {
        let columns = [
            GridItem(.flexible(), spacing: 10),
            GridItem(.flexible(), spacing: 10)
        ]

        VStack(alignment: .leading, spacing: 10) {
            Text("Key Specs")
                .font(.headline)
                .foregroundStyle(Palette.primaryText)

            LazyVGrid(columns: columns, spacing: 10) {
                ForEach(specs) { spec in
                    VStack(alignment: .leading, spacing: 4) {
                        Text(spec.label)
                            .font(.caption)
                            .foregroundStyle(Palette.secondaryText)
                            .lineLimit(1)
                        Text(spec.formattedValue)
                            .font(.system(.subheadline, design: .monospaced).weight(.semibold))
                            .foregroundStyle(Palette.primaryText)
                            .lineLimit(1)
                            .minimumScaleFactor(0.8)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(12)
                    .background(Palette.surface)
                    .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                    .overlay(
                        RoundedRectangle(cornerRadius: 12, style: .continuous)
                            .stroke(Palette.border, lineWidth: 1)
                    )
                }
            }
        }
    }

    @ViewBuilder
    private func datasheetButton(_ datasheet: Datasheet) -> some View {
        Button {
            openDatasheet(datasheet)
        } label: {
            HStack(spacing: 12) {
                Image(systemName: "doc.richtext")
                    .font(.title3)
                    .foregroundStyle(Palette.neonRed)

                VStack(alignment: .leading, spacing: 2) {
                    Text("Open Manufacturer Datasheet")
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(Palette.primaryText)
                    let meta = [datasheet.doc, datasheet.rev.map { "Rev \($0)" }, datasheet.date]
                        .compactMap { $0 }
                        .joined(separator: " • ")
                    if !meta.isEmpty {
                        Text(meta)
                            .font(.system(.caption, design: .monospaced))
                            .foregroundStyle(Palette.secondaryText)
                    }
                }

                Spacer()

                Image(systemName: "arrow.up.right")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(Palette.secondaryText)
            }
            .padding(14)
            .background(Palette.surface)
            .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .stroke(Palette.borderStrong, lineWidth: 1)
            )
        }
        .buttonStyle(.plain)
    }

    private func openDatasheet(_ datasheet: Datasheet) {
        guard let url = URL(string: datasheet.url) else { return }
        let mode = DatasheetOpenMode(rawValue: datasheetModeRaw) ?? .inApp
        switch mode {
        case .inApp:
            datasheetSheetURL = IdentifiableURL(url: url)
        case .defaultBrowser:
            openURL(url)
        }
    }
}

private struct IdentifiableURL: Identifiable {
    let id = UUID()
    let url: URL
}
