import Foundation

public enum ResistorSeries: String, Codable, Sendable, CaseIterable, Hashable {
    case e24 = "E24"
    case e96 = "E96"

    public var baseValues: [Double] {
        switch self {
        case .e24:
            return [
                1.0, 1.1, 1.2, 1.3, 1.5, 1.6, 1.8, 2.0,
                2.2, 2.4, 2.7, 3.0, 3.3, 3.6, 3.9, 4.3,
                4.7, 5.1, 5.6, 6.2, 6.8, 7.5, 8.2, 9.1
            ]
        case .e96:
            return [
                1.00, 1.02, 1.05, 1.07, 1.10, 1.13, 1.15, 1.18,
                1.21, 1.24, 1.27, 1.30, 1.33, 1.37, 1.40, 1.43,
                1.47, 1.50, 1.54, 1.58, 1.62, 1.65, 1.69, 1.74,
                1.78, 1.82, 1.87, 1.91, 1.96, 2.00, 2.05, 2.10,
                2.15, 2.21, 2.26, 2.32, 2.37, 2.43, 2.49, 2.55,
                2.61, 2.67, 2.74, 2.80, 2.87, 2.94, 3.01, 3.09,
                3.16, 3.24, 3.32, 3.40, 3.48, 3.57, 3.65, 3.74,
                3.83, 3.92, 4.02, 4.12, 4.22, 4.32, 4.42, 4.53,
                4.64, 4.75, 4.87, 4.99, 5.11, 5.23, 5.36, 5.49,
                5.62, 5.76, 5.90, 6.04, 6.19, 6.34, 6.49, 6.65,
                6.81, 6.98, 7.15, 7.32, 7.50, 7.68, 7.87, 8.06,
                8.25, 8.45, 8.66, 8.87, 9.09, 9.31, 9.53, 9.76
            ]
        }
    }

    public func nearestValue(to targetOhms: Double) -> Double {
        guard targetOhms.isFinite, targetOhms > 0 else { return 0 }
        let decade = floor(log10(targetOhms))
        let scale = pow(10.0, decade)
        var best = baseValues[0] * scale
        var bestDiff = abs(log(best / targetOhms))

        for expOffset in -1...1 {
            let mult = pow(10.0, decade + Double(expOffset))
            for base in baseValues {
                let candidate = base * mult
                let diff = abs(log(candidate / targetOhms))
                if diff < bestDiff {
                    bestDiff = diff
                    best = candidate
                }
            }
        }
        return best
    }
}

public enum CalculatorError: Error, Sendable, Equatable {
    case nonFiniteInput
    case nonPositiveReferenceVoltage
    case targetVoltageBelowReference
    case nonPositiveResistance
    case negativeResistance
    case nonPositiveCapacitance
    case negativeAdjustmentCurrent
}

public struct FeedbackDividerResult: Sendable, Equatable {
    public let idealTopOhms: Double
    public let nearestTopOhms: Double
    public let actualVout: Double
    public let errorPercent: Double
    public let series: ResistorSeries

    public init(
        idealTopOhms: Double,
        nearestTopOhms: Double,
        actualVout: Double,
        errorPercent: Double,
        series: ResistorSeries
    ) {
        self.idealTopOhms = idealTopOhms
        self.nearestTopOhms = nearestTopOhms
        self.actualVout = actualVout
        self.errorPercent = errorPercent
        self.series = series
    }
}

public struct LM317Result: Sendable, Equatable {
    public let vout: Double
    public let dividerVoltage: Double
    public let adjustmentOffsetVoltage: Double

    public init(vout: Double, dividerVoltage: Double, adjustmentOffsetVoltage: Double) {
        self.vout = vout
        self.dividerVoltage = dividerVoltage
        self.adjustmentOffsetVoltage = adjustmentOffsetVoltage
    }
}

public struct LM317DesignResult: Sendable, Equatable {
    public let idealR2Ohms: Double
    public let nearestR2Ohms: Double
    public let actualVout: Double
    public let errorPercent: Double
    public let series: ResistorSeries

    public init(
        idealR2Ohms: Double,
        nearestR2Ohms: Double,
        actualVout: Double,
        errorPercent: Double,
        series: ResistorSeries
    ) {
        self.idealR2Ohms = idealR2Ohms
        self.nearestR2Ohms = nearestR2Ohms
        self.actualVout = actualVout
        self.errorPercent = errorPercent
        self.series = series
    }
}

public struct NE555AstableResult: Sendable, Equatable {
    public let frequencyHz: Double
    public let periodSeconds: Double
    public let highTimeSeconds: Double
    public let lowTimeSeconds: Double
    public let dutyCycle: Double

    public var dutyCyclePercent: Double { dutyCycle * 100.0 }

    public init(
        frequencyHz: Double,
        periodSeconds: Double,
        highTimeSeconds: Double,
        lowTimeSeconds: Double,
        dutyCycle: Double
    ) {
        self.frequencyHz = frequencyHz
        self.periodSeconds = periodSeconds
        self.highTimeSeconds = highTimeSeconds
        self.lowTimeSeconds = lowTimeSeconds
        self.dutyCycle = dutyCycle
    }
}

public enum Calculators {
    public static func fbDivider(
        vref: Double,
        vout: Double,
        rBottom: Double,
        series: ResistorSeries
    ) throws -> FeedbackDividerResult {
        guard vref.isFinite, vout.isFinite, rBottom.isFinite else {
            throw CalculatorError.nonFiniteInput
        }
        guard vref > 0 else {
            throw CalculatorError.nonPositiveReferenceVoltage
        }
        guard rBottom > 0 else {
            throw CalculatorError.nonPositiveResistance
        }
        guard vout >= vref else {
            throw CalculatorError.targetVoltageBelowReference
        }
        if vout == vref {
            return FeedbackDividerResult(
                idealTopOhms: 0.0,
                nearestTopOhms: 0.0,
                actualVout: vref,
                errorPercent: 0.0,
                series: series
            )
        }
        let idealTop = rBottom * (vout / vref - 1.0)
        let nearestTop = series.nearestValue(to: idealTop)
        let actualVout = vref * (1.0 + nearestTop / rBottom)
        let errorPercent = ((actualVout - vout) / vout) * 100.0
        return FeedbackDividerResult(
            idealTopOhms: idealTop,
            nearestTopOhms: nearestTop,
            actualVout: actualVout,
            errorPercent: errorPercent,
            series: series
        )
    }

    public static func lm317(
        r1: Double,
        r2: Double,
        iAdjMicroAmps: Double = 50.0,
        vref: Double = 1.25
    ) throws -> LM317Result {
        guard r1.isFinite, r2.isFinite, iAdjMicroAmps.isFinite, vref.isFinite else {
            throw CalculatorError.nonFiniteInput
        }
        guard vref > 0 else {
            throw CalculatorError.nonPositiveReferenceVoltage
        }
        guard r1 > 0 else {
            throw CalculatorError.nonPositiveResistance
        }
        guard r2 >= 0 else {
            throw CalculatorError.negativeResistance
        }
        guard iAdjMicroAmps >= 0 else {
            throw CalculatorError.negativeAdjustmentCurrent
        }
        let dividerVoltage = vref * (1.0 + r2 / r1)
        let adjustmentOffset = (iAdjMicroAmps * 1e-6) * r2
        return LM317Result(
            vout: dividerVoltage + adjustmentOffset,
            dividerVoltage: dividerVoltage,
            adjustmentOffsetVoltage: adjustmentOffset
        )
    }

    public static func lm317ForVout(
        vout: Double,
        r1: Double = 240.0,
        iAdjMicroAmps: Double = 50.0,
        vref: Double = 1.25,
        series: ResistorSeries = .e24
    ) throws -> LM317DesignResult {
        guard vout.isFinite, r1.isFinite, iAdjMicroAmps.isFinite, vref.isFinite else {
            throw CalculatorError.nonFiniteInput
        }
        guard vref > 0 else {
            throw CalculatorError.nonPositiveReferenceVoltage
        }
        guard r1 > 0 else {
            throw CalculatorError.nonPositiveResistance
        }
        guard iAdjMicroAmps >= 0 else {
            throw CalculatorError.negativeAdjustmentCurrent
        }
        guard vout >= vref else {
            throw CalculatorError.targetVoltageBelowReference
        }
        if vout == vref {
            return LM317DesignResult(
                idealR2Ohms: 0.0,
                nearestR2Ohms: 0.0,
                actualVout: vref,
                errorPercent: 0.0,
                series: series
            )
        }
        let iAdj = iAdjMicroAmps * 1e-6
        let idealR2 = (vout - vref) / (vref / r1 + iAdj)
        let nearestR2 = series.nearestValue(to: idealR2)
        let actual = try lm317(r1: r1, r2: nearestR2, iAdjMicroAmps: iAdjMicroAmps, vref: vref).vout
        let errorPercent = ((actual - vout) / vout) * 100.0
        return LM317DesignResult(
            idealR2Ohms: idealR2,
            nearestR2Ohms: nearestR2,
            actualVout: actual,
            errorPercent: errorPercent,
            series: series
        )
    }

    public static func ne555Astable(
        r1: Double,
        r2: Double,
        capacitanceFarads: Double
    ) throws -> NE555AstableResult {
        guard r1.isFinite, r2.isFinite, capacitanceFarads.isFinite else {
            throw CalculatorError.nonFiniteInput
        }
        guard r1 > 0, r2 > 0 else {
            throw CalculatorError.nonPositiveResistance
        }
        guard capacitanceFarads > 0 else {
            throw CalculatorError.nonPositiveCapacitance
        }
        let ln2 = log(2.0)
        let highTime = ln2 * (r1 + r2) * capacitanceFarads
        let lowTime = ln2 * r2 * capacitanceFarads
        let period = highTime + lowTime
        let frequency = 1.0 / period
        let dutyCycle = highTime / period
        return NE555AstableResult(
            frequencyHz: frequency,
            periodSeconds: period,
            highTimeSeconds: highTime,
            lowTimeSeconds: lowTime,
            dutyCycle: dutyCycle
        )
    }

    public static func formatResistance(_ ohms: Double) -> String {
        if ohms <= 0 {
            return "0 Ω"
        }
        if ohms >= 1_000_000.0 {
            return formatCompactNumber(ohms / 1_000_000.0) + " MΩ"
        }
        if ohms >= 1_000.0 {
            return formatCompactNumber(ohms / 1_000.0) + " kΩ"
        }
        return formatCompactNumber(ohms) + " Ω"
    }

    public static func formatFrequency(_ hz: Double) -> String {
        if hz >= 1_000_000.0 {
            return formatCompactNumber(hz / 1_000_000.0) + " MHz"
        }
        if hz >= 1_000.0 {
            return formatCompactNumber(hz / 1_000.0) + " kHz"
        }
        return formatCompactNumber(hz) + " Hz"
    }

    private static func formatCompactNumber(_ value: Double) -> String {
        let rounded = (value * 100.0).rounded() / 100.0
        if rounded == rounded.rounded() {
            return String(Int(rounded))
        }
        let oneDecimal = (value * 10.0).rounded() / 10.0
        if abs(rounded - oneDecimal) < 0.001 {
            return String(format: "%.1f", oneDecimal)
        }
        return String(format: "%.2f", rounded)
    }
}
