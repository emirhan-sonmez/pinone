import SwiftUI
import PinOneKit

struct SearchScreen: View {
    @Bindable var model: AppModel
    let onSelectPart: (String) -> Void
    let onOpenSettings: () -> Void

    @FocusState private var isSearchFocused: Bool

    var body: some View {
        VStack(spacing: 0) {
            searchHeader
            Divider().overlay(Palette.border)

            ScrollView {
                LazyVStack(alignment: .leading, spacing: 12) {
                    if isQueryEmpty {
                        emptyQueryContent
                    } else if model.searchResults.isEmpty {
                        noResultsView
                    } else {
                        ForEach(model.searchResults) { result in
                            PartResultCard(
                                entry: result.entry,
                                partRecord: model.loadedParts[result.entry.id],
                                matchedMarking: result.matchKind == .exactMarking ? result.matchedText : nil,
                                isFavorite: model.isFavorite(id: result.entry.id)
                            )
                            .onAppear {
                                model.requestThumbnailLoad(id: result.entry.id)
                            }
                            .onTapGesture {
                                isSearchFocused = false
                                onSelectPart(result.entry.id)
                            }
                        }
                    }
                }
                .padding(.horizontal, 16)
                .padding(.top, 14)
                .padding(.bottom, 28)
            }
            .scrollDismissesKeyboard(.interactively)
        }
        .background(Palette.background.ignoresSafeArea())
        .navigationBarHidden(true)
        .onAppear {
            if !model.demoConfig.isDemo {
                isSearchFocused = true
            }
        }
    }

    private var isQueryEmpty: Bool {
        model.query.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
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
                    }
                    .accessibilityLabel("Clear search")
                }
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 11)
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
                    .frame(width: 42, height: 42)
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
        if !model.favoriteEntries.isEmpty {
            sectionHeader("Favorites", systemImage: "star.fill")
            ForEach(model.favoriteEntries) { entry in
                cardButton(entry: entry)
            }
        }

        if !model.recentEntries.isEmpty {
            sectionHeader("Recents", systemImage: "clock")
                .padding(.top, model.favoriteEntries.isEmpty ? 0 : 8)
            ForEach(model.recentEntries) { entry in
                cardButton(entry: entry)
            }
        }

        if model.favoriteEntries.isEmpty && model.recentEntries.isEmpty && !model.indexEntries.isEmpty {
            sectionHeader("Sample Library", systemImage: "cpu")
            ForEach(model.indexEntries) { entry in
                cardButton(entry: entry)
            }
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

    private func cardButton(entry: IndexEntry) -> some View {
        PartResultCard(
            entry: entry,
            partRecord: model.loadedParts[entry.id],
            matchedMarking: nil,
            isFavorite: model.isFavorite(id: entry.id)
        )
        .onAppear {
            model.requestThumbnailLoad(id: entry.id)
        }
        .onTapGesture {
            isSearchFocused = false
            onSelectPart(entry.id)
        }
    }

    private var noResultsView: some View {
        VStack(spacing: 14) {
            Image(systemName: "cpu.fill")
                .font(.system(size: 34))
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

private struct PartResultCard: View {
    let entry: IndexEntry
    let partRecord: PartRecord?
    let matchedMarking: String?
    let isFavorite: Bool

    var body: some View {
        HStack(spacing: 14) {
            thumbnailView
                .frame(width: 78, height: 68)
                .background(Palette.background)
                .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: 10, style: .continuous)
                        .stroke(Palette.border, lineWidth: 1)
                )

            VStack(alignment: .leading, spacing: 4) {
                HStack(spacing: 6) {
                    Text(entry.name)
                        .font(.headline.weight(.bold))
                        .foregroundStyle(Palette.primaryText)
                        .lineLimit(1)

                    if let matchedMarking {
                        Text(matchedMarking)
                            .font(.system(.caption2, design: .monospaced).weight(.semibold))
                            .foregroundStyle(Palette.neonRed)
                            .padding(.horizontal, 6)
                            .padding(.vertical, 2)
                            .background(Palette.neonRedSoft)
                            .clipShape(Capsule())
                    }

                    Spacer()

                    if isFavorite {
                        Image(systemName: "star.fill")
                            .font(.caption2)
                            .foregroundStyle(Palette.neonRed)
                    }
                }

                Text(entry.manufacturer)
                    .font(.caption)
                    .foregroundStyle(Palette.tertiaryText)
                    .lineLimit(1)

                Text(entry.summary)
                    .font(.caption)
                    .foregroundStyle(Palette.secondaryText)
                    .lineLimit(1)

                if !entry.packages.isEmpty {
                    Text(entry.packages.joined(separator: "  •  "))
                        .font(.system(.caption2, design: .monospaced))
                        .foregroundStyle(Palette.neonRed.opacity(0.9))
                        .lineLimit(1)
                }
            }
        }
        .padding(12)
        .background(Palette.surface)
        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .stroke(Palette.border, lineWidth: 1)
        )
        .contentShape(Rectangle())
    }

    @ViewBuilder
    private var thumbnailView: some View {
        if let partRecord, let firstVariant = partRecord.variants.first {
            PinoutCanvas(
                variant: firstVariant,
                partName: partRecord.name,
                pinDefinitions: partRecord.pins,
                style: .compact
            )
            .padding(4)
        } else {
            Image(systemName: "cpu")
                .font(.title3)
                .foregroundStyle(Palette.tertiaryText)
        }
    }
}
