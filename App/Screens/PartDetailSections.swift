import SwiftUI
import PinOneKit

struct DetailPinoutCard: View {
    let part: PartRecord
    let variant: PartVariant
    let selectedPinName: String?
    let pinMatch: PinMatchResult?
    let onSelectPin: (String) -> Void
    let onExpand: () -> Void
    let onCopyPinList: () -> Void

    private var canvasHeight: CGFloat {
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

    var body: some View {
        PinoutCanvas(
            variant: variant,
            partName: part.name,
            pinDefinitions: part.pins,
            style: .detail,
            selectedPinName: selectedPinName,
            highlightedPinNumbers: pinMatch?.matchedPinNumbers,
            highlightExposedPad: pinMatch?.matchesExposedPad ?? false,
            onSelectPin: onSelectPin
        )
        .frame(maxWidth: .infinity)
        .frame(height: canvasHeight)
        .padding(.vertical, 10)
        .padding(.horizontal, 4)
        .background(Palette.background)
        .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .stroke(Palette.border, lineWidth: 1)
        )
        .overlay(alignment: .topTrailing) {
            Button(action: onExpand) {
                Image(systemName: "arrow.up.left.and.arrow.down.right")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(Palette.primaryText)
                    .frame(width: 32, height: 32)
                    .background(Palette.surface.opacity(0.9))
                    .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
                    .overlay(
                        RoundedRectangle(cornerRadius: 8, style: .continuous)
                            .stroke(Palette.border, lineWidth: 1)
                    )
                    .frame(minWidth: 44, minHeight: 44)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .padding(4)
            .accessibilityLabel("Expand pinout")
        }
        .contextMenu {
            Button(action: onCopyPinList) {
                Label("Copy pin list", systemImage: "doc.on.doc")
            }
        }
    }
}

struct VariantWarningBanner: View {
    let note: String

    var body: some View {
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
}

struct PartSpecsGrid: View {
    let specs: [PartSpec]
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    private var columns: [GridItem] {
        if dynamicTypeSize.isAccessibilitySize {
            return [GridItem(.flexible(), spacing: 10)]
        }
        return [
            GridItem(.flexible(), spacing: 10),
            GridItem(.flexible(), spacing: 10)
        ]
    }

    var body: some View {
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
                            .fixedSize(horizontal: false, vertical: true)
                        Text(spec.formattedValue)
                            .font(.system(.subheadline, design: .monospaced).weight(.semibold))
                            .foregroundStyle(Palette.primaryText)
                            .fixedSize(horizontal: false, vertical: true)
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
}

struct DatasheetActionButton: View {
    let datasheet: Datasheet
    let page: Int?
    let action: () -> Void

    private var metadataLine: String {
        let parts = [datasheet.doc, datasheet.rev.map { "Rev \($0)" }, datasheet.date].compactMap { $0 }
        return parts.isEmpty ? "Manufacturer Datasheet" : parts.joined(separator: " • ")
    }

    private var detailLine: String {
        if let page {
            return "Pinout on page \(page)"
        }
        return "Open manufacturer datasheet"
    }

    var body: some View {
        Button(action: action) {
            HStack(spacing: 12) {
                Image(systemName: "doc.richtext")
                    .font(.title3)
                    .foregroundStyle(Palette.neonRed)

                VStack(alignment: .leading, spacing: 3) {
                    Text(metadataLine)
                        .font(.system(.subheadline, design: .monospaced).weight(.semibold))
                        .foregroundStyle(Palette.primaryText)
                        .multilineTextAlignment(.leading)
                        .fixedSize(horizontal: false, vertical: true)

                    Text(detailLine)
                        .font(.footnote.weight(page == nil ? .regular : .semibold))
                        .foregroundStyle(page == nil ? Palette.secondaryText : Palette.neonRed)
                        .multilineTextAlignment(.leading)
                        .fixedSize(horizontal: false, vertical: true)
                }

                Spacer(minLength: 4)

                Image(systemName: "arrow.up.right")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(Palette.secondaryText)
            }
            .padding(14)
            .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
            .background(Palette.surface)
            .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .stroke(Palette.borderStrong, lineWidth: 1)
            )
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("datasheet-source-line")
        .accessibilityLabel("\(metadataLine). \(detailLine)")
        .accessibilityHint("Opens the manufacturer datasheet")
    }
}

struct ReportProblemButton: View {
    let copiedAddressNotice: Bool
    let action: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Button(action: action) {
                HStack(spacing: 10) {
                    Image(systemName: "envelope")
                        .font(.subheadline)
                        .foregroundStyle(Palette.secondaryText)

                    Text("Report a problem")
                        .font(.subheadline.weight(.medium))
                        .foregroundStyle(Palette.secondaryText)
                        .fixedSize(horizontal: false, vertical: true)

                    Spacer(minLength: 4)

                    Image(systemName: "chevron.right")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(Palette.tertiaryText)
                }
                .padding(.horizontal, 14)
                .padding(.vertical, 12)
                .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
                .background(Palette.surface)
                .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                        .stroke(Palette.border, lineWidth: 1)
                )
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)

            if copiedAddressNotice {
                Text("Mail unavailable. Copied \(PinReport.recipient)")
                    .font(.caption)
                    .foregroundStyle(Palette.secondaryText)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.horizontal, 4)
            }
        }
    }
}

struct PartNotFoundView: View {
    let partId: String

    var body: some View {
        ContentUnavailableView(
            "Part Not Found",
            systemImage: "cpu",
            description: Text("No pinout record was found for \(partId).")
        )
    }
}

struct PartLoadFailedView: View {
    let onRetry: () -> Void

    var body: some View {
        ContentUnavailableView {
            Label("Could not load", systemImage: "exclamationmark.triangle")
        } description: {
            Text("Check your connection and try again.")
        } actions: {
            Button(action: onRetry) {
                Text("Retry")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(Palette.primaryText)
                    .padding(.horizontal, 22)
                    .frame(minHeight: 44)
                    .background(Palette.neonRed)
                    .clipShape(Capsule())
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
        }
    }
}

struct DetailToastPill: View {
    let message: String

    var body: some View {
        Text(message)
            .font(.footnote.weight(.semibold))
            .foregroundStyle(Palette.primaryText)
            .padding(.horizontal, 14)
            .padding(.vertical, 10)
            .background(Palette.surfaceElevated)
            .clipShape(Capsule())
            .overlay(
                Capsule()
                    .stroke(Palette.borderStrong, lineWidth: 1)
            )
            .padding(.bottom, 20)
            .transition(.opacity)
    }
}
