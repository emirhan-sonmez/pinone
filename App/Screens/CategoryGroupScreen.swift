import SwiftUI
import PinOneKit

struct CategoryGroupScreen: View {
    let model: AppModel
    let groupID: CategoryGroupID
    let onSelectCategory: (PartCategory) -> Void

    private var group: CategoryGroup {
        CategoryCatalog.group(for: groupID)
    }

    private var summaries: [CategorySummary] {
        CategoryCatalog.categorySummaries(for: groupID, in: model.indexEntries)
    }

    private var totalParts: Int {
        summaries.reduce(0) { $0 + $1.count }
    }

    var body: some View {
        ScrollView {
            LazyVStack(alignment: .leading, spacing: 12) {
                groupHeader

                ForEach(summaries) { summary in
                    CategorySummaryRow(summary: summary) {
                        onSelectCategory(summary.category)
                    }
                }
            }
            .padding(.horizontal, 16)
            .padding(.top, 12)
            .padding(.bottom, 28)
        }
        .background(Palette.background.ignoresSafeArea())
        .navigationTitle(group.title)
        .navigationBarTitleDisplayMode(.inline)
        .toolbarBackground(Palette.background, for: .navigationBar)
    }

    private var groupHeader: some View {
        HStack(alignment: .top, spacing: 12) {
            Image(systemName: group.symbolName)
                .font(.title2.weight(.semibold))
                .foregroundStyle(Palette.neonRed)
                .frame(width: 32, alignment: .center)
                .accessibilityHidden(true)

            VStack(alignment: .leading, spacing: 4) {
                Text(group.description)
                    .font(.subheadline)
                    .foregroundStyle(Palette.secondaryText)
                    .fixedSize(horizontal: false, vertical: true)

                Text(totalParts == 1 ? "1 part" : "\(totalParts) parts")
                    .font(.caption.weight(.medium))
                    .foregroundStyle(Palette.tertiaryText)
            }

            Spacer(minLength: 0)
        }
        .padding(14)
        .background(Palette.surface)
        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .stroke(Palette.border, lineWidth: 1)
        )
        .accessibilityElement(children: .combine)
    }
}

private struct CategorySummaryRow: View {
    let summary: CategorySummary
    let action: () -> Void

    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    private var countText: String {
        summary.count == 1 ? "1 part" : "\(summary.count) parts"
    }

    private var examplesText: String {
        summary.examplePartNames.joined(separator: ", ")
    }

    private var accessibilityText: String {
        if examplesText.isEmpty {
            return "\(summary.category.displayTitle), \(countText)"
        }
        return "\(summary.category.displayTitle), \(countText), examples: \(examplesText)"
    }

    var body: some View {
        Button(action: action) {
            VStack(alignment: .leading, spacing: 6) {
                if dynamicTypeSize.isAccessibilitySize {
                    VStack(alignment: .leading, spacing: 4) {
                        Text(summary.category.displayTitle)
                            .font(.headline.weight(.semibold))
                            .foregroundStyle(Palette.primaryText)
                            .multilineTextAlignment(.leading)
                            .fixedSize(horizontal: false, vertical: true)

                        HStack(spacing: 6) {
                            Text(countText)
                                .font(.caption.weight(.medium))
                                .foregroundStyle(Palette.neonRed)
                            Spacer(minLength: 4)
                            Image(systemName: "chevron.right")
                                .font(.caption.weight(.semibold))
                                .foregroundStyle(Palette.tertiaryText)
                        }
                    }
                } else {
                    HStack(alignment: .firstTextBaseline, spacing: 8) {
                        Text(summary.category.displayTitle)
                            .font(.headline.weight(.semibold))
                            .foregroundStyle(Palette.primaryText)
                            .multilineTextAlignment(.leading)
                            .fixedSize(horizontal: false, vertical: true)

                        Spacer(minLength: 8)

                        Text(countText)
                            .font(.caption.weight(.medium))
                            .foregroundStyle(Palette.secondaryText)
                            .fixedSize(horizontal: true, vertical: false)

                        Image(systemName: "chevron.right")
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(Palette.tertiaryText)
                    }
                }

                if !examplesText.isEmpty {
                    Text(examplesText)
                        .font(.system(.caption, design: .monospaced))
                        .foregroundStyle(Palette.secondaryText)
                        .multilineTextAlignment(.leading)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            .padding(14)
            .frame(maxWidth: .infinity, minHeight: 56, alignment: .leading)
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
        .accessibilityLabel(accessibilityText)
        .accessibilityHint("Opens parts in this category")
        .accessibilityIdentifier("explore-category-\(summary.category.rawValue)")
    }
}
