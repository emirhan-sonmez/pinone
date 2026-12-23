import SwiftUI
import PinOneKit

struct SearchScreen: View {
    @Bindable var model: AppModel
    let onSelectPart: (String, String?, String?) -> Void
    let onSelectGroup: (CategoryGroupSummary) -> Void
    let onOpenSettings: () -> Void

    @FocusState private var isSearchFocused: Bool
    @State private var selectedMarkingPinCount: Int?
    @State private var didInitialFocus = false

    var body: some View {
        VStack(spacing: 0) {
            searchHeader
            Divider().overlay(Palette.border)

            ScrollView {
                LazyVStack(alignment: .leading, spacing: 12) {
                    if !model.isIndexLoaded {
                        EmptyView()
                    } else if isQueryEmpty {
                        emptyQueryContent
                    } else if model.searchResults.isEmpty {
                        noResultsView
                    } else {
                        searchResultsContent
                    }
                }
                .padding(.horizontal, 16)
                .padding(.top, 12)
                .padding(.bottom, 28)
            }
            .scrollDismissesKeyboard(.interactively)
        }
        .background(Palette.background.ignoresSafeArea())
        .navigationBarHidden(true)
        .onAppear {
            if !model.demoConfig.isDemo && !didInitialFocus {
                didInitialFocus = true
                isSearchFocused = true
            }
        }
        .onChange(of: model.query) { _, _ in
            selectedMarkingPinCount = nil
        }
    }

    private var isQueryEmpty: Bool {
        model.query.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    @ViewBuilder
    private var searchResultsContent: some View {
        if let markingGroup = model.markingMatchGroup {
            MarkingCandidatesSection(
                group: markingGroup,
                selectedPinCount: $selectedMarkingPinCount,
                onAppearCandidate: { partId in
                    model.requestPartIfNeeded(id: partId)
                },
                onSelectCandidate: { candidate in
                    isSearchFocused = false
                    onSelectPart(candidate.partId, candidate.variantId, nil)
                }
            )
        }

        if let first = model.searchResults.first {
            let firstRecord = model.loadedParts[first.entry.id]
            let firstVariantId = firstRecord?.preferredVariantId(forQuery: model.query)

            HeroResultCard(
                result: first,
                partRecord: firstRecord,
                initialVariantId: firstVariantId,
                isFavorite: model.isFavorite(id: first.entry.id),
                isClearLead: first.matchKind.isClearLead,
                onOpenDetails: { variantId, pinName in
                    isSearchFocused = false
                    onSelectPart(first.entry.id, variantId, pinName)
                }
            )
            .id("\(first.entry.id)-\(firstVariantId ?? "")")
            .onAppear {
                model.requestPartIfNeeded(id: first.entry.id)
            }

            let remaining = Array(model.searchResults.dropFirst())
            if !remaining.isEmpty {
                if first.matchKind.isClearLead {
                    sectionHeader("Other Matches", systemImage: "square.stack")
                        .padding(.top, 4)
                }

                ForEach(remaining) { result in
                    let record = model.loadedParts[result.entry.id]
                    let preferredVariant = record?.preferredVariant(forQuery: model.query) ?? record?.variants.first
                    let preferredVariantId = record?.preferredVariantId(forQuery: model.query)
                    PartResultCard(
                        entry: result.entry,
                        partRecord: record,
                        preferredVariant: preferredVariant,
                        matchedMarking: result.matchKind == .exactMarking ? result.matchedText : nil,
                        isFavorite: model.isFavorite(id: result.entry.id)
                    )
                    .onAppear {
                        model.requestPartIfNeeded(id: result.entry.id)
                    }
                    .onTapGesture {
                        isSearchFocused = false
                        onSelectPart(result.entry.id, preferredVariantId, nil)
                    }
                }
            }
        }
    }

    private var searchHeader: some View {
        HStack(spacing: 10) {
            HStack(spacing: 8) {
                Image(systemName: "magnifyingglass")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(Palette.neonRed)

                TextField("Part number or chip marking", text: $model.query)
                    .focused($isSearchFocused)
                    .textInputAutocapitalization(.characters)
                    .autocorrectionDisabled()
                    .submitLabel(.search)
                    .font(.system(.body, design: .monospaced))
                    .foregroundStyle(Palette.primaryText)

                if !model.query.isEmpty {
                    Button {
                        model.query = ""
                    } label: {
                        Image(systemName: "xmark.circle.fill")
                            .foregroundStyle(Palette.secondaryText)
                            .frame(minWidth: 44, minHeight: 44)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("Clear search")
                }
            }
            .padding(.leading, 12)
            .padding(.trailing, model.query.isEmpty ? 12 : 2)
            .frame(minHeight: 44)
            .background(Palette.surface)
            .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .stroke(isSearchFocused ? Palette.neonRed.opacity(0.65) : Palette.border, lineWidth: 1)
            )

            Button {
                isSearchFocused = false
                onOpenSettings()
            } label: {
                Image(systemName: "gearshape")
                    .font(.body.weight(.medium))
                    .foregroundStyle(Palette.secondaryText)
                    .frame(width: 44, height: 44)
                    .background(Palette.surface)
                    .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                    .overlay(
                        RoundedRectangle(cornerRadius: 12, style: .continuous)
                            .stroke(Palette.border, lineWidth: 1)
                    )
            }
            .accessibilityLabel("Settings")
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 12)
        .background(Palette.background)
    }

    @ViewBuilder
    private var emptyQueryContent: some View {
        let hasFavorites = !model.favoriteEntries.isEmpty
        let hasRecents = !model.recentEntries.isEmpty

        if hasFavorites {
            sectionHeader("Favorites", systemImage: "star.fill")
            partStrip(entries: model.favoriteEntries, identifier: "favorites")
        }

        if hasRecents {
            sectionHeader("Recents", systemImage: "clock")
                .padding(.top, hasFavorites ? 4 : 0)
            partStrip(entries: model.recentEntries, identifier: "recents")
        }

        if !model.exploreGroups.isEmpty {
            ExploreSection(groups: model.exploreGroups) { summary in
                isSearchFocused = false
                onSelectGroup(summary)
            }
            .padding(.top, (hasFavorites || hasRecents) ? 8 : 0)
        }
    }

    private func sectionHeader(_ title: String, systemImage: String) -> some View {
        HStack(spacing: 6) {
            Image(systemName: systemImage)
                .font(.caption.weight(.semibold))
                .foregroundStyle(Palette.neonRed)
            Text(title.uppercased())
                .font(.caption.weight(.semibold))
                .tracking(0.8)
                .foregroundStyle(Palette.secondaryText)
            Spacer()
        }
        .padding(.horizontal, 2)
    }

    private func partStrip(entries: [IndexEntry], identifier: String) -> some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                ForEach(entries) { entry in
                    Button {
                        isSearchFocused = false
                        onSelectPart(entry.id, nil, nil)
                    } label: {
                        VStack(alignment: .leading, spacing: 3) {
                            Text(entry.name)
                                .font(.subheadline.weight(.semibold))
                                .foregroundStyle(Palette.primaryText)
                            Text(entry.category.displayTitle)
                                .font(.caption)
                                .foregroundStyle(Palette.secondaryText)
                        }
                        .lineLimit(1)
                        .padding(.horizontal, 12)
                        .padding(.vertical, 9)
                        .frame(minHeight: 44)
                        .background(Palette.surface)
                        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                        .overlay(
                            RoundedRectangle(cornerRadius: 12, style: .continuous)
                                .stroke(Palette.border, lineWidth: 1)
                        )
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityIdentifier("\(identifier)-\(entry.id)")
                    .onAppear {
                        model.requestPartIfNeeded(id: entry.id)
                    }
                }
            }
            .padding(.horizontal, 16)
        }
        .fixedSize(horizontal: false, vertical: true)
        .padding(.horizontal, -16)
    }

    private var noResultsView: some View {
        VStack(spacing: 14) {
            Image(systemName: "magnifyingglass")
                .font(.system(size: 30, weight: .medium))
                .foregroundStyle(Palette.neonRed.opacity(0.8))

            Text("No match for \"\(model.query)\"")
                .font(.headline)
                .foregroundStyle(Palette.primaryText)

            Text("Try typing the marking code printed on top of the chip (for example L2H, 358, or MEGA328P), or remove ordering suffixes.")
                .font(.subheadline)
                .foregroundStyle(Palette.secondaryText)
                .multilineTextAlignment(.center)
                .padding(.horizontal, 12)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 48)
    }
}
