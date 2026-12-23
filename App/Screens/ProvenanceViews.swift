import SwiftUI
import PinOneKit

struct ProvenanceStatusBanner: View {
    let status: ProvenanceStatus?
    let onTap: () -> Void

    private var isUnconfirmed: Bool {
        !(status?.isConfirmed ?? false)
    }

    private var message: String {
        switch status {
        case .verified:
            return "Individually checked against the datasheet"
        case .crosschecked:
            return "Pins confirmed by a second independent source"
        case .ai, nil:
            return "Read from the datasheet automatically. Check the datasheet before you solder."
        }
    }

    private var iconName: String {
        switch status {
        case .verified:
            return "checkmark.seal"
        case .crosschecked:
            return "checkmark.circle"
        case .ai, nil:
            return "exclamationmark.triangle.fill"
        }
    }

    var body: some View {
        Button(action: onTap) {
            HStack(alignment: .center, spacing: 10) {
                Image(systemName: iconName)
                    .font(.subheadline)
                    .foregroundStyle(isUnconfirmed ? Palette.warning : Palette.secondaryText)

                Text(message)
                    .font(.footnote)
                    .foregroundStyle(isUnconfirmed ? Palette.warning : Palette.secondaryText)
                    .multilineTextAlignment(.leading)
                    .fixedSize(horizontal: false, vertical: true)

                Spacer(minLength: 4)

                Image(systemName: "info.circle")
                    .font(.footnote)
                    .foregroundStyle(isUnconfirmed ? Palette.warning.opacity(0.8) : Palette.tertiaryText)
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 10)
            .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
            .background(isUnconfirmed ? Palette.warningSurface : Palette.surface)
            .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .stroke(isUnconfirmed ? Palette.warning.opacity(0.35) : Palette.border, lineWidth: 1)
            )
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityHint("Shows how pinout verification levels work")
    }
}

struct ProvenanceInfoSheet: View {
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    Text("Pinouts in Pin One are marked with how far they have been checked against manufacturer datasheets.")
                        .font(.subheadline)
                        .foregroundStyle(Palette.secondaryText)
                        .fixedSize(horizontal: false, vertical: true)

                    levelCard(
                        icon: "checkmark.seal",
                        title: "Verified",
                        subtitle: "Individually checked against the datasheet",
                        detail: "A human compared the pin numbers, names, and package drawing directly against the official datasheet.",
                        isWarning: false
                    )

                    levelCard(
                        icon: "checkmark.circle",
                        title: "Cross-checked",
                        subtitle: "Pins confirmed by a second independent source",
                        detail: "Pin assignments were checked against a second independent source, such as another extraction pass or symbol library, and matched.",
                        isWarning: false
                    )

                    levelCard(
                        icon: "exclamationmark.triangle.fill",
                        title: "Unconfirmed",
                        subtitle: "Read from the datasheet automatically",
                        detail: "Extracted automatically and not yet confirmed by a second source or a person. Always check the manufacturer datasheet before you solder.",
                        isWarning: true
                    )
                }
                .padding(16)
            }
            .background(Palette.background.ignoresSafeArea())
            .navigationTitle("Verification Levels")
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

    private func levelCard(
        icon: String,
        title: String,
        subtitle: String,
        detail: String,
        isWarning: Bool
    ) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 8) {
                Image(systemName: icon)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(isWarning ? Palette.warning : Palette.primaryText)
                Text(title)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(isWarning ? Palette.warning : Palette.primaryText)
            }

            Text(subtitle)
                .font(.footnote.weight(.medium))
                .foregroundStyle(isWarning ? Palette.warning.opacity(0.9) : Palette.primaryText.opacity(0.9))
                .fixedSize(horizontal: false, vertical: true)

            Text(detail)
                .font(.footnote)
                .foregroundStyle(Palette.secondaryText)
                .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(14)
        .background(isWarning ? Palette.warningSurface : Palette.surface)
        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .stroke(isWarning ? Palette.warning.opacity(0.35) : Palette.border, lineWidth: 1)
        )
    }
}

struct UnconfirmedBadge: View {
    var body: some View {
        Text("Unconfirmed")
            .font(.caption2.weight(.semibold))
            .foregroundStyle(Palette.warning)
            .padding(.horizontal, 6)
            .padding(.vertical, 2)
            .background(Palette.warningSurface)
            .clipShape(Capsule())
            .overlay(
                Capsule()
                    .stroke(Palette.warning.opacity(0.35), lineWidth: 0.75)
            )
            .fixedSize(horizontal: true, vertical: false)
    }
}
