import SwiftUI
import PinOneKit

struct ExploreSection: View {
    let groups: [CategoryGroupSummary]
    let onSelectGroup: (CategoryGroupSummary) -> Void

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
            HStack(spacing: 6) {
                Image(systemName: "square.grid.2x2")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(Palette.neonRed)
                Text("EXPLORE")
                    .font(.caption.weight(.semibold))
                    .tracking(0.8)
                    .foregroundStyle(Palette.secondaryText)
                Spacer()
            }
            .padding(.horizontal, 2)
            .accessibilityAddTraits(.isHeader)

            LazyVGrid(columns: columns, alignment: .leading, spacing: 10) {
                ForEach(groups) { summary in
                    ExploreGroupTile(summary: summary) {
                        onSelectGroup(summary)
                    }
                }
            }
        }
    }
}

private struct ExploreGroupTile: View {
    let summary: CategoryGroupSummary
    let action: () -> Void

    private var countText: String {
        summary.count == 1 ? "1 part" : "\(summary.count) parts"
    }

    var body: some View {
        Button(action: action) {
            VStack(alignment: .leading, spacing: 8) {
                Image(systemName: summary.group.symbolName)
                    .font(.title3.weight(.semibold))
                    .foregroundStyle(Palette.neonRed)
                    .accessibilityHidden(true)

                Text(summary.group.title)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(Palette.primaryText)
                    .multilineTextAlignment(.leading)
                    .fixedSize(horizontal: false, vertical: true)

                Spacer(minLength: 2)

                Text(countText)
                    .font(.caption)
                    .foregroundStyle(Palette.secondaryText)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .padding(12)
            .frame(maxWidth: .infinity, minHeight: 96, maxHeight: .infinity, alignment: .topLeading)
            .background(Palette.surface)
            .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .stroke(Palette.border, lineWidth: 1)
            )
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(summary.group.title), \(countText)")
        .accessibilityHint(summary.directCategory != nil ? "Opens parts list" : "Opens categories")
        .accessibilityIdentifier("explore-group-\(summary.group.id.rawValue)")
    }
}
