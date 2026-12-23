import SwiftUI
import PinOneKit

struct HeroResultCard: View {
    let result: SearchResult
    let partRecord: PartRecord?
    let initialVariantId: String?
    let isFavorite: Bool
    let isClearLead: Bool
    let onOpenDetails: (String?, String?) -> Void

    @State private var selectedVariantId: String?
    @State private var selectedPinName: String?

    init(
        result: SearchResult,
        partRecord: PartRecord?,
        initialVariantId: String?,
        isFavorite: Bool,
        isClearLead: Bool,
        onOpenDetails: @escaping (String?, String?) -> Void
    ) {
        self.result = result
        self.partRecord = partRecord
        self.initialVariantId = initialVariantId
        self.isFavorite = isFavorite
        self.isClearLead = isClearLead
        self.onOpenDetails = onOpenDetails

        let resolvedVariantId: String?
        if let partRecord {
            if let initialVariantId, partRecord.variants.contains(where: { $0.id == initialVariantId }) {
                resolvedVariantId = initialVariantId
            } else {
                resolvedVariantId = partRecord.variants.first?.id
            }
        } else {
            resolvedVariantId = initialVariantId
        }
        self._selectedVariantId = State(initialValue: resolvedVariantId)
        self._selectedPinName = State(initialValue: nil)
    }

    private var activeVariant: PartVariant? {
        guard let partRecord else { return nil }
        if let selectedVariantId, let match = partRecord.variants.first(where: { $0.id == selectedVariantId }) {
            return match
        }
        return partRecord.variants.first
    }

    private var isUnconfirmed: Bool {
        let status = partRecord?.provenance.status ?? result.entry.status
        return !(status?.isConfirmed ?? false)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            heroHeader

            if let partRecord, let variant = activeVariant {
                if partRecord.variants.count > 1 {
                    heroVariantChips(part: partRecord, active: variant)
                }

                heroPinoutSection(part: partRecord, variant: variant)

                heroPinInfoLine(part: partRecord, variant: variant)

                if let note = variant.note, !note.isEmpty {
                    heroWarningLine(note)
                }
            } else {
                PinoutSkeletonView()
                    .frame(maxWidth: .infinity)
                    .frame(height: 280)
                    .background(Palette.background)
                    .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                    .overlay(
                        RoundedRectangle(cornerRadius: 12, style: .continuous)
                            .stroke(Palette.border, lineWidth: 1)
                    )
            }
        }
        .padding(14)
        .background(Palette.surface)
        .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .stroke(isClearLead ? Palette.neonRed.opacity(0.42) : Palette.border, lineWidth: 1)
        )
    }

    private var heroHeader: some View {
        HStack(alignment: .top, spacing: 10) {
            VStack(alignment: .leading, spacing: 3) {
                HStack(spacing: 6) {
                    Text(result.entry.name)
                        .font(.title2.weight(.bold))
                        .foregroundStyle(Palette.primaryText)
                        .lineLimit(1)

                    if result.matchKind == .exactMarking {
                        Text(result.matchedText)
                            .font(.system(.caption2, design: .monospaced).weight(.semibold))
                            .foregroundStyle(Palette.neonRed)
                            .padding(.horizontal, 6)
                            .padding(.vertical, 2)
                            .background(Palette.neonRedSoft)
                            .clipShape(Capsule())
                    }

                    if isFavorite {
                        Image(systemName: "star.fill")
                            .font(.caption2)
                            .foregroundStyle(Palette.neonRed)
                    }
                }

                HStack(spacing: 6) {
                    Text(result.entry.manufacturer)
                        .font(.caption.weight(.medium))
                        .foregroundStyle(Palette.tertiaryText)
                        .lineLimit(1)

                    if isUnconfirmed {
                        UnconfirmedBadge()
                    }
                }

                Text(result.entry.summary)
                    .font(.footnote)
                    .foregroundStyle(Palette.secondaryText)
                    .lineLimit(2)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .contentShape(Rectangle())
            .onTapGesture {
                onOpenDetails(activeVariant?.id ?? initialVariantId, selectedPinName)
            }

            Button {
                onOpenDetails(activeVariant?.id ?? initialVariantId, selectedPinName)
            } label: {
                HStack(spacing: 4) {
                    Text("Details")
                        .font(.caption.weight(.semibold))
                    Image(systemName: "chevron.right")
                        .font(.caption2.weight(.bold))
                }
                .foregroundStyle(Palette.primaryText)
                .padding(.horizontal, 10)
                .padding(.vertical, 7)
                .background(Palette.surfaceElevated)
                .clipShape(Capsule())
                .overlay(
                    Capsule()
                        .stroke(Palette.borderStrong, lineWidth: 1)
                )
                .frame(minHeight: 44)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
        }
    }

    private func heroVariantChips(part: PartRecord, active: PartVariant) -> some View {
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
                            .padding(.horizontal, 11)
                            .padding(.vertical, 6)
                            .background(isSelected ? Palette.neonRedSoft : Palette.background)
                            .clipShape(Capsule())
                            .overlay(
                                Capsule()
                                    .stroke(isSelected ? Palette.neonRed : Palette.border, lineWidth: 1)
                            )
                            .frame(minHeight: 44)
                            .contentShape(Rectangle())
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

    private func heroPinoutSection(part: PartRecord, variant: PartVariant) -> some View {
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
        .frame(height: heroCanvasHeight(for: variant))
        .padding(.vertical, 6)
        .padding(.horizontal, 4)
        .background(Palette.background)
        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .stroke(Palette.border, lineWidth: 1)
        )
    }

    private func heroCanvasHeight(for variant: PartVariant) -> CGFloat {
        switch variant.package.family {
        case .quad:
            return variant.package.count >= 40 ? 320 : 300
        case .dual:
            let rows = (variant.package.count + 1) / 2
            return min(320, max(280, CGFloat(rows) * 24 + 80))
        case .sot:
            return 280
        case .single:
            return 280
        case .grid:
            return 280
        }
    }

    @ViewBuilder
    private func heroPinInfoLine(part: PartRecord, variant: PartVariant) -> some View {
        if let pinName = selectedPinName, let info = part.pins[pinName] {
            let matchingNumbers = variant.pins.filter { $0.name == pinName }.map(\.n)
            let isPad = variant.package.exposedPad == pinName
            let badgeText = formatPinBadge(numbers: matchingNumbers, includesPad: isPad)

            VStack(alignment: .leading, spacing: 6) {
                HStack(spacing: 8) {
                    Text(badgeText)
                        .font(.system(.caption2, design: .monospaced).weight(.bold))
                        .foregroundStyle(Palette.primaryText)
                        .padding(.horizontal, 7)
                        .padding(.vertical, 2)
                        .background(Palette.surfaceElevated)
                        .clipShape(RoundedRectangle(cornerRadius: 5, style: .continuous))

                    Text(pinName)
                        .font(.system(.subheadline, design: .monospaced).weight(.bold))
                        .foregroundStyle(Palette.neonRed)

                    Spacer()

                    Text(info.type.rawValue.uppercased())
                        .font(.system(.caption2, design: .monospaced).weight(.semibold))
                        .foregroundStyle(Palette.pinTypeColor(info.type))
                        .padding(.horizontal, 7)
                        .padding(.vertical, 2)
                        .background(Palette.pinTypeColor(info.type).opacity(0.14))
                        .clipShape(Capsule())
                }

                Text(info.desc)
                    .font(.caption)
                    .foregroundStyle(Palette.primaryText.opacity(0.92))
                    .fixedSize(horizontal: false, vertical: true)
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 10)
            .background(Palette.background)
            .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .stroke(Palette.neonRed.opacity(0.45), lineWidth: 1)
            )
        } else {
            HStack(spacing: 8) {
                Image(systemName: "hand.tap")
                    .font(.caption)
                    .foregroundStyle(Palette.secondaryText)
                Text("Tap any pin to inspect its type and function.")
                    .font(.caption)
                    .foregroundStyle(Palette.secondaryText)
                Spacer()
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 9)
            .background(Palette.background)
            .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .stroke(Palette.border, lineWidth: 1)
            )
        }
    }

    private func heroWarningLine(_ note: String) -> some View {
        HStack(alignment: .top, spacing: 8) {
            Image(systemName: "exclamationmark.triangle.fill")
                .font(.caption)
                .foregroundStyle(Palette.warning)
                .padding(.top, 1)
            Text(note)
                .font(.caption)
                .foregroundStyle(Palette.warning)
                .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 0)
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 8)
        .background(Palette.warningSurface)
        .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .stroke(Palette.warning.opacity(0.35), lineWidth: 1)
        )
    }

    private func formatPinBadge(numbers: [String], includesPad: Bool) -> String {
        var tokens = numbers.map { "PIN \($0)" }
        if includesPad {
            tokens.append("TAB")
        }
        return tokens.isEmpty ? "PIN" : tokens.joined(separator: " / ")
    }
}
