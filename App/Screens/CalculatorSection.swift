import SwiftUI
import PinOneKit

struct CalculatorSection: View {
    let calculators: [PartCalculator]

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("Calculator")
                .font(.headline)
                .foregroundStyle(Palette.primaryText)

            ForEach(Array(calculators.enumerated()), id: \.offset) { _, calculator in
                switch calculator.type {
                case .fbDivider:
                    FeedbackDividerCalculatorCard(spec: calculator)
                case .lm317Adj:
                    LM317CalculatorCard(spec: calculator)
                case .ne555Astable:
                    NE555AstableCalculatorCard(spec: calculator)
                case .rcFilter:
                    RCFilterCalculatorCard(spec: calculator)
                }
            }
        }
    }
}

private struct FeedbackDividerCalculatorCard: View {
    let spec: PartCalculator
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    @State private var targetVoutText: String = "3.3"
    @State private var rBottomKOhmsText: String = "10"
    @State private var series: ResistorSeries = .e96

    private var vref: Double { spec.vref ?? 0.6 }
    private var topName: String { spec.rTop ?? "R1" }
    private var bottomName: String { spec.rBottom ?? "R2" }

    var body: some View {
        let result = compute()
        VStack(alignment: .leading, spacing: 12) {
            if dynamicTypeSize.isAccessibilitySize {
                VStack(alignment: .leading, spacing: 4) {
                    Text("Feedback Resistor Divider")
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(Palette.primaryText)
                        .fixedSize(horizontal: false, vertical: true)
                    Text("VREF \(formatVolts(vref))")
                        .font(.system(.caption, design: .monospaced))
                        .foregroundStyle(Palette.secondaryText)
                }
            } else {
                HStack {
                    Text("Feedback Resistor Divider")
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(Palette.primaryText)
                    Spacer()
                    Text("VREF \(formatVolts(vref))")
                        .font(.system(.caption, design: .monospaced))
                        .foregroundStyle(Palette.secondaryText)
                }
            }

            AdaptiveStack(vertical: dynamicTypeSize.isAccessibilitySize, spacing: 10) {
                CalculatorInputField(title: "Target VOUT (V)", text: $targetVoutText)
                CalculatorInputField(title: "\(bottomName) (kΩ)", text: $rBottomKOhmsText)
            }

            Picker("Series", selection: $series) {
                ForEach(ResistorSeries.allCases, id: \.self) { option in
                    Text(option.rawValue).tag(option)
                }
            }
            .pickerStyle(.segmented)

            switch result {
            case .success(let value):
                AdaptiveStack(vertical: dynamicTypeSize.isAccessibilitySize, spacing: 10) {
                    CalculatorReadout(
                        label: "Ideal \(topName)",
                        value: Calculators.formatResistance(value.idealTopOhms),
                        accent: false
                    )
                    CalculatorReadout(
                        label: "Nearest \(series.rawValue)",
                        value: Calculators.formatResistance(value.nearestTopOhms),
                        accent: true
                    )
                    CalculatorReadout(
                        label: "Actual VOUT",
                        value: String(format: "%.3f V", value.actualVout),
                        footnote: String(format: "%+.2f%%", value.errorPercent),
                        accent: false
                    )
                }
            case .failure(let failure):
                Text(failure.message)
                    .font(.caption)
                    .foregroundStyle(Palette.warning)
                    .fixedSize(horizontal: false, vertical: true)
            }

            CalculatorNotesView(notes: spec.notes)
        }
        .padding(14)
        .background(Palette.surface)
        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .stroke(Palette.border, lineWidth: 1)
        )
    }

    private func compute() -> Result<FeedbackDividerResult, CalculatorMessageError> {
        guard let vout = parseDouble(targetVoutText), let rBottomK = parseDouble(rBottomKOhmsText) else {
            return .failure(CalculatorMessageError("Enter numeric values for VOUT and \(bottomName)."))
        }
        do {
            let output = try Calculators.fbDivider(
                vref: vref,
                vout: vout,
                rBottom: rBottomK * 1_000.0,
                series: series
            )
            return .success(output)
        } catch CalculatorError.targetVoltageBelowReference {
            return .failure(CalculatorMessageError("Target VOUT must be at least \(formatVolts(vref))."))
        } catch {
            return .failure(CalculatorMessageError("Enter positive values."))
        }
    }
}

private struct LM317CalculatorCard: View {
    let spec: PartCalculator
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    @State private var targetVoutText: String = "5.0"
    @State private var r1OhmsText: String = "240"
    @State private var series: ResistorSeries = .e24

    private var vref: Double { spec.vref ?? 1.25 }
    private var iadjUa: Double { spec.iadjUa ?? 50.0 }
    private var r1Name: String { spec.rTop ?? "R1" }
    private var r2Name: String { spec.rBottom ?? "R2" }

    var body: some View {
        let result = compute()
        VStack(alignment: .leading, spacing: 12) {
            if dynamicTypeSize.isAccessibilitySize {
                VStack(alignment: .leading, spacing: 4) {
                    Text("Output Voltage Divider")
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(Palette.primaryText)
                        .fixedSize(horizontal: false, vertical: true)
                    Text("IADJ \(Int(iadjUa)) uA")
                        .font(.system(.caption, design: .monospaced))
                        .foregroundStyle(Palette.secondaryText)
                }
            } else {
                HStack {
                    Text("Output Voltage Divider")
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(Palette.primaryText)
                    Spacer()
                    Text("IADJ \(Int(iadjUa)) uA")
                        .font(.system(.caption, design: .monospaced))
                        .foregroundStyle(Palette.secondaryText)
                }
            }

            AdaptiveStack(vertical: dynamicTypeSize.isAccessibilitySize, spacing: 10) {
                CalculatorInputField(title: "Target VOUT (V)", text: $targetVoutText)
                CalculatorInputField(title: "\(r1Name) (Ω)", text: $r1OhmsText)
            }

            Picker("Series", selection: $series) {
                ForEach(ResistorSeries.allCases, id: \.self) { option in
                    Text(option.rawValue).tag(option)
                }
            }
            .pickerStyle(.segmented)

            switch result {
            case .success(let value):
                AdaptiveStack(vertical: dynamicTypeSize.isAccessibilitySize, spacing: 10) {
                    CalculatorReadout(
                        label: "Ideal \(r2Name)",
                        value: Calculators.formatResistance(value.idealR2Ohms),
                        accent: false
                    )
                    CalculatorReadout(
                        label: "Nearest \(series.rawValue)",
                        value: Calculators.formatResistance(value.nearestR2Ohms),
                        accent: true
                    )
                    CalculatorReadout(
                        label: "Actual VOUT",
                        value: String(format: "%.3f V", value.actualVout),
                        footnote: String(format: "%+.2f%%", value.errorPercent),
                        accent: false
                    )
                }
            case .failure(let failure):
                Text(failure.message)
                    .font(.caption)
                    .foregroundStyle(Palette.warning)
                    .fixedSize(horizontal: false, vertical: true)
            }

            CalculatorNotesView(notes: spec.notes)
        }
        .padding(14)
        .background(Palette.surface)
        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .stroke(Palette.border, lineWidth: 1)
        )
    }

    private func compute() -> Result<LM317DesignResult, CalculatorMessageError> {
        guard let vout = parseDouble(targetVoutText), let r1 = parseDouble(r1OhmsText) else {
            return .failure(CalculatorMessageError("Enter numeric values for VOUT and \(r1Name)."))
        }
        do {
            let output = try Calculators.lm317ForVout(
                vout: vout,
                r1: r1,
                iAdjMicroAmps: iadjUa,
                vref: vref,
                series: series
            )
            return .success(output)
        } catch CalculatorError.targetVoltageBelowReference {
            return .failure(CalculatorMessageError("Target VOUT must be at least \(formatVolts(vref))."))
        } catch {
            return .failure(CalculatorMessageError("Enter positive values."))
        }
    }
}

private struct NE555AstableCalculatorCard: View {
    let spec: PartCalculator
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    @State private var r1KOhmsText: String = "1"
    @State private var r2KOhmsText: String = "10"
    @State private var capMicroFaradsText: String = "10"

    var body: some View {
        let result = compute()
        VStack(alignment: .leading, spacing: 12) {
            Text("Astable Oscillator")
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(Palette.primaryText)

            AdaptiveStack(vertical: dynamicTypeSize.isAccessibilitySize, spacing: 8) {
                CalculatorInputField(title: "R1 (kΩ)", text: $r1KOhmsText)
                CalculatorInputField(title: "R2 (kΩ)", text: $r2KOhmsText)
                CalculatorInputField(title: "C (uF)", text: $capMicroFaradsText)
            }

            switch result {
            case .success(let value):
                AdaptiveStack(vertical: dynamicTypeSize.isAccessibilitySize, spacing: 10) {
                    CalculatorReadout(
                        label: "Frequency",
                        value: Calculators.formatFrequency(value.frequencyHz),
                        accent: true
                    )
                    CalculatorReadout(
                        label: "Duty Cycle",
                        value: String(format: "%.1f%%", value.dutyCyclePercent),
                        accent: false
                    )
                    CalculatorReadout(
                        label: "Period",
                        value: formatTime(value.periodSeconds),
                        accent: false
                    )
                }
            case .failure(let failure):
                Text(failure.message)
                    .font(.caption)
                    .foregroundStyle(Palette.warning)
                    .fixedSize(horizontal: false, vertical: true)
            }

            CalculatorNotesView(notes: spec.notes)
        }
        .padding(14)
        .background(Palette.surface)
        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .stroke(Palette.border, lineWidth: 1)
        )
    }

    private func compute() -> Result<NE555AstableResult, CalculatorMessageError> {
        guard let r1 = parseDouble(r1KOhmsText),
              let r2 = parseDouble(r2KOhmsText),
              let cap = parseDouble(capMicroFaradsText) else {
            return .failure(CalculatorMessageError("Enter numeric values for R1, R2, and C."))
        }
        do {
            let output = try Calculators.ne555Astable(
                r1: r1 * 1_000.0,
                r2: r2 * 1_000.0,
                capacitanceFarads: cap * 1e-6
            )
            return .success(output)
        } catch {
            return .failure(CalculatorMessageError("R1, R2, and C must be positive."))
        }
    }
}

private struct RCFilterCalculatorCard: View {
    let spec: PartCalculator
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    @State private var rKOhmsText: String = "10"
    @State private var capNanoFaradsText: String = "100"

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("RC Low-Pass Cutoff")
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(Palette.primaryText)

            AdaptiveStack(vertical: dynamicTypeSize.isAccessibilitySize, spacing: 10) {
                CalculatorInputField(title: "R (kΩ)", text: $rKOhmsText)
                CalculatorInputField(title: "C (nF)", text: $capNanoFaradsText)
            }

            if let r = parseDouble(rKOhmsText), let c = parseDouble(capNanoFaradsText), r > 0, c > 0 {
                let fc = 1.0 / (2.0 * Double.pi * (r * 1_000.0) * (c * 1e-9))
                CalculatorReadout(label: "Cutoff (-3 dB)", value: Calculators.formatFrequency(fc), accent: true)
            } else {
                Text("Enter positive values for R and C.")
                    .font(.caption)
                    .foregroundStyle(Palette.warning)
            }

            CalculatorNotesView(notes: spec.notes)
        }
        .padding(14)
        .background(Palette.surface)
        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .stroke(Palette.border, lineWidth: 1)
        )
    }
}

private struct CalculatorInputField: View {
    let title: String
    @Binding var text: String

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title)
                .font(.caption2)
                .foregroundStyle(Palette.secondaryText)
            TextField("", text: $text)
                .keyboardType(.decimalPad)
                .font(.system(.callout, design: .monospaced))
                .foregroundStyle(Palette.primaryText)
                .padding(.horizontal, 10)
                .padding(.vertical, 8)
                .background(Palette.surfaceElevated)
                .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: 8, style: .continuous)
                        .stroke(Palette.border, lineWidth: 1)
                )
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

private struct AdaptiveStack<Content: View>: View {
    let vertical: Bool
    let spacing: CGFloat
    @ViewBuilder let content: () -> Content

    var body: some View {
        if vertical {
            VStack(alignment: .leading, spacing: spacing, content: content)
        } else {
            HStack(spacing: spacing, content: content)
        }
    }
}

private struct CalculatorReadout: View {
    let label: String
    let value: String
    var footnote: String? = nil
    let accent: Bool
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(label)
                .font(.caption2)
                .foregroundStyle(Palette.secondaryText)
                .lineLimit(dynamicTypeSize.isAccessibilitySize ? nil : 1)
                .fixedSize(horizontal: false, vertical: true)
            Text(value)
                .font(.system(.subheadline, design: .monospaced).weight(.semibold))
                .foregroundStyle(accent ? Palette.neonRed : Palette.primaryText)
                .lineLimit(dynamicTypeSize.isAccessibilitySize ? nil : 1)
                .minimumScaleFactor(dynamicTypeSize.isAccessibilitySize ? 1.0 : 0.75)
                .fixedSize(horizontal: false, vertical: true)
            if let footnote {
                Text(footnote)
                    .font(.system(.caption2, design: .monospaced))
                    .foregroundStyle(Palette.tertiaryText)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(10)
        .background(accent ? Palette.neonRedSoft : Palette.surfaceElevated)
        .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .stroke(accent ? Palette.neonRed.opacity(0.45) : Palette.border, lineWidth: 1)
        )
    }
}

private struct CalculatorNotesView: View {
    let notes: [String]?

    var body: some View {
        if let notes, !notes.isEmpty {
            VStack(alignment: .leading, spacing: 4) {
                ForEach(notes, id: \.self) { note in
                    Text("• \(note)")
                        .font(.caption)
                        .foregroundStyle(Palette.secondaryText)
                }
            }
        }
    }
}

private struct CalculatorMessageError: Error {
    let message: String
    init(_ message: String) {
        self.message = message
    }
}

private func parseDouble(_ raw: String) -> Double? {
    Double(raw.replacingOccurrences(of: ",", with: ".").trimmingCharacters(in: .whitespaces))
}

private func formatVolts(_ value: Double) -> String {
    String(format: "%.2f V", value)
}

private func formatTime(_ seconds: Double) -> String {
    if seconds >= 1.0 {
        return String(format: "%.2f s", seconds)
    }
    if seconds >= 1e-3 {
        return String(format: "%.2f ms", seconds * 1e3)
    }
    return String(format: "%.1f us", seconds * 1e6)
}
