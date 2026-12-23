import SwiftUI
import PinOneKit

struct MarkingCandidatesSection: View {
    let group: MarkingMatchGroup
    @Binding var selectedPinCount: Int?
    let onAppearCandidate: (String) -> Void
    let onSelectCandidate: (MarkingCandidate) -> Void

    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    private var visibleCandidates: [MarkingCandidate] {
        group.filtered(pinCount: selectedPinCount)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .center, spacing: 8) {
                Image(systemName: "tag.fill")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(Palette.warning)
                Text("Chip marking \(group.queryMarking): \(group.candidates.count) possible parts")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(Palette.warning)
                    .fixedSize(horizontal: false, vertical: true)
                Spacer(minLength: 0)
            }
            .padding(.horizontal, 2)

            if group.hasMultiplePinCounts {
                pinCountFilterBar
            }

            VStack(spacing: 8) {
                ForEach(visibleCandidates) { candidate in
                    candidateRow(candidate)
                        .onAppear {
                            onAppearCandidate(candidate.partId)
                        }
                }
            }
        }
        .padding(12)
        .background(Palette.warningSurface)
        .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .stroke(Palette.warning.opacity(0.38), lineWidth: 1)
        )
    }

    private var pinCountFilterBar: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                filterChip(title: "All (\(group.candidates.count))", isSelected: selectedPinCount == nil) {
                    selectedPinCount = nil
                }

                ForEach(group.distinctPinCounts, id: \.self) { count in
                    filterChip(title: "\(count) pins", isSelected: selectedPinCount == count) {
                        selectedPinCount = (selectedPinCount == count) ? nil : count
                    }
                }
            }
        }
    }

    private func filterChip(title: String, isSelected: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title)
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
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }

    private func candidateRow(_ candidate: MarkingCandidate) -> some View {
        let packageBadge = formatPackageBadge(packageName: candidate.packageName, pinCount: candidate.pinCount)

        return Button {
            onSelectCandidate(candidate)
        } label: {
            VStack(alignment: .leading, spacing: 4) {
                if dynamicTypeSize.isAccessibilitySize {
                    VStack(alignment: .leading, spacing: 4) {
                        Text(candidate.partName)
                            .font(.headline.weight(.bold))
                            .foregroundStyle(Palette.primaryText)
                            .fixedSize(horizontal: false, vertical: true)
                        packagePill(packageBadge)
                    }
                } else {
                    HStack(spacing: 8) {
                        Text(candidate.partName)
                            .font(.headline.weight(.bold))
                            .foregroundStyle(Palette.primaryText)
                            .lineLimit(1)

                        if let variantLabel = candidate.variantLabel,
                           variantLabel != candidate.packageName,
                           variantLabel != candidate.partName {
                            Text(variantLabel)
                                .font(.system(.caption, design: .monospaced))
                                .foregroundStyle(Palette.secondaryText)
                                .lineLimit(1)
                        }

                        Spacer(minLength: 4)

                        packagePill(packageBadge)

                        Image(systemName: "chevron.right")
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(Palette.tertiaryText)
                    }
                }

                HStack(spacing: 5) {
                    Text(candidate.manufacturer)
                        .font(.caption)
                        .foregroundStyle(Palette.tertiaryText)
                        .lineLimit(1)
                    Text("•")
                        .font(.caption)
                        .foregroundStyle(Palette.tertiaryText)
                    Text(candidate.summary)
                        .font(.caption)
                        .foregroundStyle(Palette.secondaryText)
                        .lineLimit(dynamicTypeSize.isAccessibilitySize ? nil : 1)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            .padding(12)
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
        .accessibilityElement(children: .combine)
    }

    private func packagePill(_ text: String) -> some View {
        Text(text)
            .font(.system(.caption2, design: .monospaced).weight(.semibold))
            .foregroundStyle(Palette.neonRed)
            .padding(.horizontal, 7)
            .padding(.vertical, 3)
            .background(Palette.neonRedSoft)
            .clipShape(Capsule())
            .fixedSize(horizontal: true, vertical: false)
    }

    private func formatPackageBadge(packageName: String, pinCount: Int?) -> String {
        if let pinCount {
            return "\(packageName) • \(pinCount) pins"
        }
        return packageName
    }
}
