import SwiftUI
import PinOneKit

struct CategoryPartListScreen: View {
    let model: AppModel
    let category: PartCategory
    let onSelectPart: (String) -> Void

    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    @State private var filterText: String
    @State private var selectedManufacturer: String?
    @State private var selectedPackage: String?
    @State private var sortOrder: PartSortOrder

    init(
        model: AppModel,
        category: PartCategory,
        initialQuery: String? = nil,
        initialManufacturer: String? = nil,
        initialPackage: String? = nil,
        initialSort: PartSortOrder = .popularity,
        onSelectPart: @escaping (String) -> Void
    ) {
        self.model = model
        self.category = category
        self.onSelectPart = onSelectPart
        self._filterText = State(initialValue: initialQuery ?? "")
        self._selectedManufacturer = State(initialValue: initialManufacturer)
        self._selectedPackage = State(initialValue: initialPackage)
        self._sortOrder = State(initialValue: initialSort)
    }

    private var categoryEntries: [IndexEntry] {
        model.parts(in: category)
    }

    private var hasActiveFilters: Bool {
        !filterText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            || selectedManufacturer != nil
            || selectedPackage != nil
    }

    private var filteredEntries: [IndexEntry] {
        CategoryCatalog.filter(
            entries: categoryEntries,
            query: filterText,
            manufacturer: selectedManufacturer,
            package: selectedPackage,
            sort: sortOrder
        )
    }

    private var manufacturerFacets: [FacetCount] {
        CategoryCatalog.manufacturerCounts(
            in: categoryEntries,
            query: filterText,
            package: selectedPackage
        )
    }

    private var packageFacets: [FacetCount] {
        CategoryCatalog.packageCounts(
            in: categoryEntries,
            query: filterText,
            manufacturer: selectedManufacturer
        )
    }

    private var resultCountText: String {
        let shown = filteredEntries.count
        let total = categoryEntries.count
        if hasActiveFilters {
            return total == 1 ? "\(shown) of 1 part" : "\(shown) of \(total) parts"
        }
        return shown == 1 ? "1 part" : "\(shown) parts"
    }

    var body: some View {
        ScrollView {
            LazyVStack(alignment: .leading, spacing: 12) {
                filterField
                controlsBar
                resultsSummaryBar

                if filteredEntries.isEmpty {
                    emptyFilteredView
                } else {
                    ForEach(filteredEntries) { entry in
                        let record = model.loadedParts[entry.id]
                        Button {
                            onSelectPart(entry.id)
                        } label: {
                            PartResultCard(
                                entry: entry,
                                partRecord: record,
                                preferredVariant: record?.variants.first,
                                matchedMarking: nil,
                                isFavorite: model.isFavorite(id: entry.id)
                            )
                        }
                        .buttonStyle(.plain)
                        .accessibilityIdentifier("category-part-\(entry.id)")
                        .onAppear {
                            model.requestPartBatched(id: entry.id)
                        }
                    }
                }
            }
            .padding(.horizontal, 16)
            .padding(.top, 12)
            .padding(.bottom, 28)
        }
        .scrollDismissesKeyboard(.interactively)
        .background(Palette.background.ignoresSafeArea())
        .navigationTitle(category.displayTitle)
        .navigationBarTitleDisplayMode(.inline)
        .toolbarBackground(Palette.background, for: .navigationBar)
    }

    private var filterField: some View {
        HStack(spacing: 8) {
            Image(systemName: "magnifyingglass")
                .font(.caption.weight(.semibold))
                .foregroundStyle(Palette.neonRed)
                .accessibilityHidden(true)

            TextField("Filter parts", text: $filterText)
                .textInputAutocapitalization(.characters)
                .autocorrectionDisabled()
                .submitLabel(.search)
                .font(.system(.subheadline, design: .monospaced))
                .foregroundStyle(Palette.primaryText)
                .accessibilityIdentifier("category-filter-field")

            if !filterText.isEmpty {
                Button {
                    filterText = ""
                } label: {
                    Image(systemName: "xmark.circle.fill")
                        .font(.body)
                        .foregroundStyle(Palette.secondaryText)
                        .frame(minWidth: 44, minHeight: 44)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Clear text filter")
            }
        }
        .padding(.leading, 12)
        .padding(.trailing, filterText.isEmpty ? 12 : 2)
        .frame(minHeight: 44)
        .background(Palette.surface)
        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .stroke(filterText.isEmpty ? Palette.border : Palette.neonRed.opacity(0.6), lineWidth: 1)
        )
    }

    @ViewBuilder
    private var controlsBar: some View {
        if dynamicTypeSize.isAccessibilitySize {
            VStack(alignment: .leading, spacing: 8) {
                sortMenu
                manufacturerMenu
                packageMenu
            }
        } else {
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
                    sortMenu
                    manufacturerMenu
                    packageMenu
                }
            }
        }
    }

    private var sortMenu: some View {
        Menu {
            ForEach(PartSortOrder.allCases) { order in
                Button {
                    applyUpdate {
                        sortOrder = order
                    }
                } label: {
                    if sortOrder == order {
                        Label(order.title, systemImage: "checkmark")
                    } else {
                        Text(order.title)
                    }
                }
            }
        } label: {
            filterMenuLabel(
                icon: "arrow.up.arrow.down",
                title: sortOrder.title,
                isActive: false
            )
        }
        .accessibilityLabel("Sort order, \(sortOrder.title)")
        .accessibilityIdentifier("category-sort-menu")
    }

    private var manufacturerMenu: some View {
        facetMenu(
            icon: "building.2",
            placeholder: "Manufacturer",
            allTitle: "All manufacturers",
            accessibilityPrefix: "Manufacturer filter",
            emptyAccessibilityLabel: "Filter by manufacturer",
            identifier: "category-manufacturer-menu",
            selection: $selectedManufacturer,
            facets: manufacturerFacets
        )
    }

    private var packageMenu: some View {
        facetMenu(
            icon: "cpu",
            placeholder: "Package",
            allTitle: "All packages",
            accessibilityPrefix: "Package filter",
            emptyAccessibilityLabel: "Filter by package",
            identifier: "category-package-menu",
            selection: $selectedPackage,
            facets: packageFacets
        )
    }

    private func facetMenu(
        icon: String,
        placeholder: String,
        allTitle: String,
        accessibilityPrefix: String,
        emptyAccessibilityLabel: String,
        identifier: String,
        selection: Binding<String?>,
        facets: [FacetCount]
    ) -> some View {
        let current = selection.wrappedValue
        return Menu {
            Button {
                applyUpdate {
                    selection.wrappedValue = nil
                }
            } label: {
                if current == nil {
                    Label(allTitle, systemImage: "checkmark")
                } else {
                    Text(allTitle)
                }
            }

            if !facets.isEmpty || current != nil {
                Divider()
            }

            if let selected = current, !facets.contains(where: { $0.value == selected }) {
                Button {
                    applyUpdate {
                        selection.wrappedValue = nil
                    }
                } label: {
                    Label("\(selected) (0)", systemImage: "checkmark")
                }
            }

            ForEach(facets) { facet in
                Button {
                    applyUpdate {
                        selection.wrappedValue = facet.value
                    }
                } label: {
                    if current == facet.value {
                        Label("\(facet.value) (\(facet.count))", systemImage: "checkmark")
                    } else {
                        Text("\(facet.value) (\(facet.count))")
                    }
                }
            }
        } label: {
            filterMenuLabel(
                icon: icon,
                title: current ?? placeholder,
                isActive: current != nil
            )
        }
        .accessibilityLabel(current.map { "\(accessibilityPrefix), \($0)" } ?? emptyAccessibilityLabel)
        .accessibilityIdentifier(identifier)
    }

    private func filterMenuLabel(icon: String, title: String, isActive: Bool) -> some View {
        HStack(spacing: 6) {
            Image(systemName: icon)
                .font(.caption.weight(.semibold))
                .foregroundStyle(isActive ? Palette.neonRed : Palette.secondaryText)
            Text(title)
                .font(.caption.weight(isActive ? .semibold : .medium))
                .foregroundStyle(isActive ? Palette.primaryText : Palette.secondaryText)
                .lineLimit(dynamicTypeSize.isAccessibilitySize ? nil : 1)
                .fixedSize(horizontal: !dynamicTypeSize.isAccessibilitySize, vertical: true)
            Image(systemName: "chevron.down")
                .font(.caption2.weight(.semibold))
                .foregroundStyle(Palette.tertiaryText)
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
        .frame(minHeight: 44)
        .background(isActive ? Palette.neonRedSoft : Palette.surface)
        .clipShape(Capsule())
        .overlay(
            Capsule()
                .stroke(isActive ? Palette.neonRed : Palette.border, lineWidth: 1)
        )
        .contentShape(Rectangle())
    }

    private var resultsSummaryBar: some View {
        HStack(spacing: 10) {
            Text(resultCountText)
                .font(.caption.weight(.medium))
                .foregroundStyle(Palette.secondaryText)
                .fixedSize(horizontal: false, vertical: true)

            Spacer(minLength: 8)

            if hasActiveFilters {
                Button {
                    clearFilters()
                } label: {
                    Text("Clear filters")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(Palette.neonRed)
                        .padding(.horizontal, 8)
                        .frame(minHeight: 44)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("clear-category-filters")
            }
        }
        .padding(.horizontal, 2)
    }

    private var emptyFilteredView: some View {
        VStack(spacing: 12) {
            Image(systemName: "line.3.horizontal.decrease.circle")
                .font(.system(size: 28, weight: .medium))
                .foregroundStyle(Palette.neonRed.opacity(0.8))
                .accessibilityHidden(true)

            Text("No matching parts")
                .font(.headline)
                .foregroundStyle(Palette.primaryText)

            Text("Try clearing a filter or searching with fewer characters.")
                .font(.subheadline)
                .foregroundStyle(Palette.secondaryText)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)

            if hasActiveFilters {
                Button {
                    clearFilters()
                } label: {
                    Text("Clear filters")
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(Palette.primaryText)
                        .padding(.horizontal, 16)
                        .frame(minHeight: 44)
                        .background(Palette.neonRedSoft)
                        .clipShape(Capsule())
                        .overlay(
                            Capsule()
                                .stroke(Palette.neonRed, lineWidth: 1)
                        )
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
            }
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 40)
        .padding(.horizontal, 16)
    }

    private func clearFilters() {
        applyUpdate {
            filterText = ""
            selectedManufacturer = nil
            selectedPackage = nil
        }
    }

    private func applyUpdate(_ changes: () -> Void) {
        if reduceMotion {
            changes()
        } else {
            withAnimation(.easeOut(duration: 0.15)) {
                changes()
            }
        }
    }
}
