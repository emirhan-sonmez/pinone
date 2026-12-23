import SwiftUI
import PinOneKit

struct PartDetailHeader: View {
    let part: PartRecord
    let onSelectCategory: (PartCategory) -> Void
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            if dynamicTypeSize.isAccessibilitySize {
                VStack(alignment: .leading, spacing: 4) {
                    Text(part.name)
                        .font(.largeTitle.weight(.bold))
                        .foregroundStyle(Palette.primaryText)
                        .fixedSize(horizontal: false, vertical: true)
                    Text(part.manufacturer)
                        .font(.caption.weight(.medium))
                        .foregroundStyle(Palette.secondaryText)
                        .fixedSize(horizontal: false, vertical: true)
                }
            } else {
                HStack(alignment: .firstTextBaseline, spacing: 8) {
                    Text(part.name)
                        .font(.largeTitle.weight(.bold))
                        .foregroundStyle(Palette.primaryText)
                        .fixedSize(horizontal: false, vertical: true)
                    Spacer(minLength: 8)
                    Text(part.manufacturer)
                        .font(.caption.weight(.medium))
                        .foregroundStyle(Palette.secondaryText)
                        .multilineTextAlignment(.trailing)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }

            Text(part.summary)
                .font(.subheadline)
                .foregroundStyle(Palette.secondaryText)
                .fixedSize(horizontal: false, vertical: true)

            Button {
                onSelectCategory(part.category)
            } label: {
                HStack(spacing: 6) {
                    Image(systemName: part.category.group.symbolName)
                        .font(.caption2.weight(.semibold))
                        .foregroundStyle(Palette.neonRed)
                        .accessibilityHidden(true)
                    Text(part.category.displayTitle)
                        .font(.caption.weight(.medium))
                        .foregroundStyle(Palette.secondaryText)
                        .multilineTextAlignment(.leading)
                        .fixedSize(horizontal: false, vertical: true)
                    Image(systemName: "chevron.right")
                        .font(.caption2.weight(.semibold))
                        .foregroundStyle(Palette.tertiaryText)
                        .accessibilityHidden(true)
                }
                .padding(.horizontal, 10)
                .padding(.vertical, 6)
                .background(Palette.surface)
                .clipShape(Capsule())
                .overlay(
                    Capsule()
                        .stroke(Palette.border, lineWidth: 1)
                )
                .frame(minHeight: 44, alignment: .leading)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Category: \(part.category.displayTitle)")
            .accessibilityHint("Opens parts in this category")
            .accessibilityIdentifier("detail-category-label")
        }
    }
}

struct VariantChipsBar: View {
    let variants: [PartVariant]
    let activeVariant: PartVariant
    let onSelect: (PartVariant) -> Void

    var body: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                ForEach(variants) { variant in
                    let isSelected = variant.id == activeVariant.id
                    Button {
                        onSelect(variant)
                    } label: {
                        Text(variant.label)
                            .font(.system(.caption, design: .monospaced).weight(isSelected ? .bold : .medium))
                            .foregroundStyle(isSelected ? Palette.primaryText : Palette.secondaryText)
                            .padding(.horizontal, 12)
                            .padding(.vertical, 8)
                            .background(isSelected ? Palette.neonRedSoft : Palette.surface)
                            .clipShape(Capsule())
                            .overlay(
                                Capsule()
                                    .stroke(isSelected ? Palette.neonRed : Palette.border, lineWidth: 1)
                            )
                            .frame(minHeight: 44)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityAddTraits(isSelected ? .isSelected : [])
                }
            }
        }
    }
}

struct PartMarkingLine: View {
    let part: PartRecord
    let variant: PartVariant
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        let orderableText = variant.orderable?.first ?? part.name
        let markingsText = (variant.marking ?? []).joined(separator: ", ")

        if dynamicTypeSize.isAccessibilitySize {
            VStack(alignment: .leading, spacing: 4) {
                Text(orderableText)
                    .font(.system(.caption, design: .monospaced).weight(.medium))
                    .foregroundStyle(Palette.secondaryText)
                    .fixedSize(horizontal: false, vertical: true)
                if !markingsText.isEmpty {
                    Text("Marking \(markingsText)")
                        .font(.system(.caption, design: .monospaced).weight(.semibold))
                        .foregroundStyle(Palette.primaryText)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
        } else {
            HStack(spacing: 10) {
                Text(orderableText)
                    .font(.system(.caption, design: .monospaced).weight(.medium))
                    .foregroundStyle(Palette.secondaryText)
                    .fixedSize(horizontal: false, vertical: true)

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
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
                Spacer(minLength: 0)
            }
        }
    }
}

struct PinFindBar: View {
    @Binding var query: String
    let matchCount: Int?
    let onClear: () -> Void

    var body: some View {
        HStack(spacing: 8) {
            Image(systemName: "magnifyingglass")
                .font(.caption.weight(.semibold))
                .foregroundStyle(Palette.neonRed)

            TextField("Find a pin", text: $query)
                .textInputAutocapitalization(.characters)
                .autocorrectionDisabled()
                .submitLabel(.search)
                .font(.system(.subheadline, design: .monospaced))
                .foregroundStyle(Palette.primaryText)

            if let matchCount {
                Text(matchCount == 0 ? "No match" : (matchCount == 1 ? "1 pin" : "\(matchCount) pins"))
                    .font(.caption2.weight(.medium))
                    .foregroundStyle(matchCount == 0 ? Palette.warning : Palette.secondaryText)
                    .fixedSize(horizontal: true, vertical: false)
            }

            if !query.isEmpty {
                Button(action: onClear) {
                    Image(systemName: "xmark.circle.fill")
                        .font(.body)
                        .foregroundStyle(Palette.secondaryText)
                        .frame(minWidth: 44, minHeight: 44)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Clear pin filter")
            }
        }
        .padding(.leading, 12)
        .padding(.trailing, query.isEmpty ? 12 : 2)
        .frame(minHeight: 44)
        .background(Palette.surface)
        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .stroke(query.isEmpty ? Palette.border : Palette.neonRed.opacity(0.6), lineWidth: 1)
        )
    }
}

struct SelectedPinCard: View {
    let part: PartRecord
    let variant: PartVariant
    let selectedPinName: String?
    var emptyHint: String = "Tap any pin to inspect its type and function."

    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        if let pinName = selectedPinName, let info = part.pins[pinName] {
            let matchingNumbers = variant.pins.filter { $0.name == pinName }.map(\.n)
            let isPad = variant.package.exposedPad == pinName
            let badgeText = Self.formatPinBadge(numbers: matchingNumbers, includesPad: isPad)

            VStack(alignment: .leading, spacing: 8) {
                if dynamicTypeSize.isAccessibilitySize {
                    VStack(alignment: .leading, spacing: 6) {
                        pinNumberBadge(badgeText)
                        pinNameText(pinName)
                        pinTypeBadge(info.type)
                    }
                } else {
                    HStack(spacing: 8) {
                        pinNumberBadge(badgeText)
                        pinNameText(pinName)
                        Spacer(minLength: 4)
                        pinTypeBadge(info.type)
                    }
                }

                Text(info.desc)
                    .font(.subheadline)
                    .foregroundStyle(Palette.primaryText.opacity(0.92))
                    .fixedSize(horizontal: false, vertical: true)
            }
            .padding(14)
            .frame(maxWidth: .infinity, alignment: .leading)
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
                Text(emptyHint)
                    .font(.footnote)
                    .foregroundStyle(Palette.secondaryText)
                    .fixedSize(horizontal: false, vertical: true)
                Spacer(minLength: 0)
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 12)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Palette.surface)
            .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .stroke(Palette.border, lineWidth: 1)
            )
        }
    }

    private func pinNumberBadge(_ text: String) -> some View {
        Text(text)
            .font(.system(.caption, design: .monospaced).weight(.bold))
            .foregroundStyle(Palette.primaryText)
            .padding(.horizontal, 8)
            .padding(.vertical, 3)
            .background(Palette.surfaceElevated)
            .clipShape(RoundedRectangle(cornerRadius: 6, style: .continuous))
            .fixedSize(horizontal: false, vertical: true)
    }

    private func pinNameText(_ name: String) -> some View {
        Text(name)
            .font(.system(.headline, design: .monospaced).weight(.bold))
            .foregroundStyle(Palette.neonRed)
            .fixedSize(horizontal: false, vertical: true)
    }

    private func pinTypeBadge(_ type: PinType) -> some View {
        Text(type.rawValue.uppercased())
            .font(.system(.caption2, design: .monospaced).weight(.semibold))
            .foregroundStyle(Palette.pinTypeColor(type))
            .padding(.horizontal, 8)
            .padding(.vertical, 3)
            .background(Palette.pinTypeColor(type).opacity(0.14))
            .clipShape(Capsule())
    }

    static func formatPinBadge(numbers: [String], includesPad: Bool) -> String {
        var tokens = numbers.map { "PIN \($0)" }
        if includesPad {
            tokens.append("TAB")
        }
        return tokens.isEmpty ? "PIN" : tokens.joined(separator: " / ")
    }
}
