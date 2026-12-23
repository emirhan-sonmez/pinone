import SwiftUI
import PinOneKit

struct PackageTrapBanner: View {
    let message: String
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(alignment: .top, spacing: 10) {
                Image(systemName: "exclamationmark.triangle.fill")
                    .font(.subheadline)
                    .foregroundStyle(Palette.warning)
                    .padding(.top, 1)

                VStack(alignment: .leading, spacing: 4) {
                    Text(message)
                        .font(.footnote.weight(.medium))
                        .foregroundStyle(Palette.warning)
                        .multilineTextAlignment(.leading)
                        .fixedSize(horizontal: false, vertical: true)

                    Text("Compare pin order")
                        .font(.caption2.weight(.semibold))
                        .foregroundStyle(Palette.warning.opacity(0.85))
                }

                Spacer(minLength: 4)

                Image(systemName: "chevron.right")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(Palette.warning.opacity(0.8))
                    .padding(.top, 2)
            }
            .padding(12)
            .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
            .background(Palette.warningSurface)
            .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .stroke(Palette.warning.opacity(0.42), lineWidth: 1)
            )
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("package-trap-banner")
        .accessibilityHint("Opens a side-by-side table of differing pins")
    }
}

struct VariantComparisonSheet: View {
    let part: PartRecord
    let selectedVariant: PartVariant
    let comparisons: [VariantPinComparison]

    @Environment(\.dismiss) private var dismiss
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    Text("Pin numbers differ between variants of \(part.name) with the same pin count. Double-check the exact package and orderable code before soldering.")
                        .font(.subheadline)
                        .foregroundStyle(Palette.secondaryText)
                        .fixedSize(horizontal: false, vertical: true)

                    ForEach(comparisons) { comparison in
                        comparisonTable(for: comparison)
                    }
                }
                .padding(16)
            }
            .background(Palette.background.ignoresSafeArea())
            .navigationTitle("Pin Order Comparison")
            .navigationBarTitleDisplayMode(.inline)
            .toolbarBackground(Palette.background, for: .navigationBar)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Done") {
                        dismiss()
                    }
                    .foregroundStyle(Palette.neonRed)
                }
            }
        }
        .presentationDetents([.medium, .large])
    }

    private func comparisonTable(for comparison: VariantPinComparison) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            if dynamicTypeSize.isAccessibilitySize {
                VStack(alignment: .leading, spacing: 4) {
                    Text(selectedVariant.label)
                        .font(.system(.caption, design: .monospaced).weight(.bold))
                        .foregroundStyle(Palette.primaryText)
                    Text("vs \(comparison.otherVariantLabel)")
                        .font(.system(.caption, design: .monospaced).weight(.semibold))
                        .foregroundStyle(Palette.warning)
                }
                .padding(12)
            } else {
                HStack(spacing: 8) {
                    Text("PIN")
                        .font(.caption2.weight(.semibold))
                        .foregroundStyle(Palette.tertiaryText)
                        .frame(maxWidth: .infinity, alignment: .leading)

                    Text(selectedVariant.label)
                        .font(.system(.caption2, design: .monospaced).weight(.semibold))
                        .foregroundStyle(Palette.primaryText)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .fixedSize(horizontal: false, vertical: true)

                    Text(comparison.otherVariantLabel)
                        .font(.system(.caption2, design: .monospaced).weight(.semibold))
                        .foregroundStyle(Palette.warning)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .padding(.horizontal, 12)
                .padding(.vertical, 10)
            }

            Divider().overlay(Palette.border)

            ForEach(Array(comparison.differences.enumerated()), id: \.element.id) { index, diff in
                comparisonRow(diff: diff, comparison: comparison)
                if index < comparison.differences.count - 1 {
                    Divider().overlay(Palette.border)
                }
            }
        }
        .background(Palette.surface)
        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .stroke(Palette.borderStrong, lineWidth: 1)
        )
    }

    @ViewBuilder
    private func comparisonRow(diff: PinNumberDifference, comparison: VariantPinComparison) -> some View {
        if dynamicTypeSize.isAccessibilitySize {
            VStack(alignment: .leading, spacing: 4) {
                Text(diff.pinName)
                    .font(.system(.subheadline, design: .monospaced).weight(.bold))
                    .foregroundStyle(Palette.neonRed)
                Text("\(selectedVariant.label): Pin \(diff.selectedPinNumber)")
                    .font(.system(.footnote, design: .monospaced))
                    .foregroundStyle(Palette.primaryText)
                Text("\(comparison.otherVariantLabel): Pin \(diff.otherPinNumber)")
                    .font(.system(.footnote, design: .monospaced).weight(.semibold))
                    .foregroundStyle(Palette.warning)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(12)
            .accessibilityElement(children: .combine)
        } else {
            HStack(spacing: 8) {
                Text(diff.pinName)
                    .font(.system(.subheadline, design: .monospaced).weight(.bold))
                    .foregroundStyle(Palette.neonRed)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .fixedSize(horizontal: false, vertical: true)

                Text("Pin \(diff.selectedPinNumber)")
                    .font(.system(.subheadline, design: .monospaced).weight(.semibold))
                    .foregroundStyle(Palette.primaryText)
                    .frame(maxWidth: .infinity, alignment: .leading)

                Text("Pin \(diff.otherPinNumber)")
                    .font(.system(.subheadline, design: .monospaced).weight(.semibold))
                    .foregroundStyle(Palette.warning)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 10)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("\(diff.pinName): pin \(diff.selectedPinNumber) in \(selectedVariant.label), pin \(diff.otherPinNumber) in \(comparison.otherVariantLabel)")
        }
    }
}
