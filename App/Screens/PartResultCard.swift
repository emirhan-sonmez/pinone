import SwiftUI
import PinOneKit

struct PartResultCard: View {
    let entry: IndexEntry
    let partRecord: PartRecord?
    let preferredVariant: PartVariant?
    let matchedMarking: String?
    let isFavorite: Bool

    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    private var displayVariant: PartVariant? {
        preferredVariant ?? partRecord?.variants.first
    }

    private var isUnconfirmed: Bool {
        let status = partRecord?.provenance.status ?? entry.status
        return !(status?.isConfirmed ?? false)
    }

    private var thumbnailHeight: CGFloat {
        guard let variant = displayVariant else { return 118 }
        if variant.package.count > 32 {
            return 114
        }
        if variant.package.count > 16 {
            return 134
        }
        return 118
    }

    private var accessibilityDescription: String {
        var parts = [entry.name, entry.manufacturer, entry.summary]
        if let pkg = displayVariant?.label ?? entry.packages.first {
            parts.append(pkg)
        }
        if isUnconfirmed {
            parts.append("Unconfirmed")
        }
        if isFavorite {
            parts.append("Favorite")
        }
        return parts.joined(separator: ", ")
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            VStack(alignment: .leading, spacing: 3) {
                if dynamicTypeSize.isAccessibilitySize {
                    VStack(alignment: .leading, spacing: 4) {
                        HStack(spacing: 6) {
                            Text(entry.name)
                                .font(.headline.weight(.bold))
                                .foregroundStyle(Palette.primaryText)
                                .fixedSize(horizontal: false, vertical: true)

                            if isFavorite {
                                Image(systemName: "star.fill")
                                    .font(.caption2)
                                    .foregroundStyle(Palette.neonRed)
                            }
                        }

                        if let matchedMarking {
                            Text(matchedMarking)
                                .font(.system(.caption2, design: .monospaced).weight(.semibold))
                                .foregroundStyle(Palette.neonRed)
                                .padding(.horizontal, 6)
                                .padding(.vertical, 2)
                                .background(Palette.neonRedSoft)
                                .clipShape(Capsule())
                        }

                        if let pkgLabel = displayVariant?.label ?? entry.packages.first {
                            Text(pkgLabel)
                                .font(.system(.caption2, design: .monospaced).weight(.medium))
                                .foregroundStyle(Palette.neonRed.opacity(0.9))
                                .fixedSize(horizontal: false, vertical: true)
                        }

                        if isUnconfirmed {
                            UnconfirmedBadge()
                        }
                    }

                    Text(entry.manufacturer)
                        .font(.caption)
                        .foregroundStyle(Palette.tertiaryText)
                        .fixedSize(horizontal: false, vertical: true)

                    Text(entry.summary)
                        .font(.caption)
                        .foregroundStyle(Palette.secondaryText)
                        .fixedSize(horizontal: false, vertical: true)
                } else {
                    HStack(spacing: 6) {
                        Text(entry.name)
                            .font(.headline.weight(.bold))
                            .foregroundStyle(Palette.primaryText)
                            .lineLimit(1)
                            .layoutPriority(1)

                        if let matchedMarking {
                            Text(matchedMarking)
                                .font(.system(.caption2, design: .monospaced).weight(.semibold))
                                .foregroundStyle(Palette.neonRed)
                                .padding(.horizontal, 6)
                                .padding(.vertical, 2)
                                .background(Palette.neonRedSoft)
                                .clipShape(Capsule())
                        }

                        if let pkgLabel = displayVariant?.label ?? entry.packages.first {
                            Text(pkgLabel)
                                .font(.system(.caption2, design: .monospaced).weight(.medium))
                                .foregroundStyle(Palette.neonRed.opacity(0.9))
                                .lineLimit(1)
                        }

                        Spacer(minLength: 4)

                        if isUnconfirmed {
                            UnconfirmedBadge()
                        }

                        if isFavorite {
                            Image(systemName: "star.fill")
                                .font(.caption2)
                                .foregroundStyle(Palette.neonRed)
                        }
                    }

                    HStack(spacing: 5) {
                        Text(entry.manufacturer)
                            .font(.caption)
                            .foregroundStyle(Palette.tertiaryText)
                            .lineLimit(1)
                            .layoutPriority(1)
                        Text("•")
                            .font(.caption)
                            .foregroundStyle(Palette.tertiaryText)
                        Text(entry.summary)
                            .font(.caption)
                            .foregroundStyle(Palette.secondaryText)
                            .lineLimit(1)
                    }
                }
            }

            thumbnailView
                .frame(maxWidth: .infinity)
                .frame(height: thumbnailHeight)
                .background(Palette.background)
                .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: 10, style: .continuous)
                        .stroke(Palette.border, lineWidth: 1)
                )
        }
        .padding(12)
        .background(Palette.surface)
        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .stroke(Palette.border, lineWidth: 1)
        )
        .contentShape(Rectangle())
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(accessibilityDescription)
    }

    @ViewBuilder
    private var thumbnailView: some View {
        if let partRecord, let variant = displayVariant {
            PinoutCanvas(
                variant: variant,
                partName: partRecord.name,
                pinDefinitions: partRecord.pins,
                style: .compact
            )
            .padding(4)
        } else {
            PinoutSkeletonView()
                .padding(4)
        }
    }
}
