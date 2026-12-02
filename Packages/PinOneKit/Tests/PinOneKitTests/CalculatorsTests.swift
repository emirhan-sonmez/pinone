import Foundation
import Testing
@testable import PinOneKit

@Suite("Calculators")
struct CalculatorsTests {
    @Test("Resistor series tables have exact E24 and E96 counts and find nearest across decades")
    func resistorSeriesTables() {
        #expect(ResistorSeries.e24.baseValues.count == 24)
        #expect(ResistorSeries.e96.baseValues.count == 96)
        #expect(abs(ResistorSeries.e24.nearestValue(to: 45_000.0) - 47_000.0) < 1e-6)
        #expect(abs(ResistorSeries.e96.nearestValue(to: 45_000.0) - 45_300.0) < 1e-6)
        #expect(abs(ResistorSeries.e24.nearestValue(to: 995.0) - 1_000.0) < 1e-6)
    }

    @Test("Feedback divider calculates ideal and nearest E-series values")
    func feedbackDivider() throws {
        let e24 = try Calculators.fbDivider(vref: 0.6, vout: 3.3, rBottom: 10_000.0, series: .e24)
        #expect(abs(e24.idealTopOhms - 45_000.0) < 1e-6)
        #expect(abs(e24.nearestTopOhms - 47_000.0) < 1e-6)
        #expect(abs(e24.actualVout - 3.42) < 1e-6)

        let e96 = try Calculators.fbDivider(vref: 0.6, vout: 3.3, rBottom: 10_000.0, series: .e96)
        #expect(abs(e96.nearestTopOhms - 45_300.0) < 1e-6)
        #expect(abs(e96.actualVout - 3.318) < 1e-6)

        let unity = try Calculators.fbDivider(vref: 0.6, vout: 0.6, rBottom: 10_000.0, series: .e24)
        #expect(unity.idealTopOhms == 0.0)
        #expect(unity.actualVout == 0.6)
    }

    @Test("LM317 forward and design calculations include Iadj term")
    func lm317Calculation() throws {
        let res = try Calculators.lm317(r1: 240.0, r2: 720.0, iAdjMicroAmps: 50.0)
        #expect(abs(res.dividerVoltage - 5.0) < 1e-9)
        #expect(abs(res.adjustmentOffsetVoltage - 0.036) < 1e-9)
        #expect(abs(res.vout - 5.036) < 1e-9)

        let design = try Calculators.lm317ForVout(vout: 5.0, r1: 240.0, iAdjMicroAmps: 50.0, series: .e24)
        #expect(abs(design.nearestR2Ohms - 750.0) < 1e-6 || abs(design.nearestR2Ohms - 680.0) < 1e-6)
        #expect(abs(design.actualVout - 5.0) < 0.3)
    }

    @Test("NE555 astable calculates frequency and duty cycle")
    func ne555Astable() throws {
        let res = try Calculators.ne555Astable(r1: 1_000.0, r2: 10_000.0, capacitanceFarads: 10e-6)
        let expectedPeriod = log(2.0) * (1_000.0 + 20_000.0) * 10e-6
        let expectedFreq = 1.0 / expectedPeriod
        let expectedDuty = 11_000.0 / 21_000.0
        #expect(abs(res.periodSeconds - expectedPeriod) < 1e-9)
        #expect(abs(res.frequencyHz - expectedFreq) < 1e-6)
        #expect(abs(res.dutyCycle - expectedDuty) < 1e-9)
        #expect(res.dutyCyclePercent > 50.0)
    }

    @Test("Calculator validation rejects invalid inputs with typed errors")
    func calculatorValidationErrors() {
        #expect(throws: CalculatorError.nonPositiveReferenceVoltage) {
            _ = try Calculators.fbDivider(vref: 0.0, vout: 3.3, rBottom: 10_000.0, series: .e24)
        }
        #expect(throws: CalculatorError.targetVoltageBelowReference) {
            _ = try Calculators.fbDivider(vref: 1.2, vout: 0.9, rBottom: 10_000.0, series: .e24)
        }
        #expect(throws: CalculatorError.nonPositiveResistance) {
            _ = try Calculators.fbDivider(vref: 0.6, vout: 3.3, rBottom: -10.0, series: .e24)
        }
        #expect(throws: CalculatorError.negativeAdjustmentCurrent) {
            _ = try Calculators.lm317(r1: 240.0, r2: 720.0, iAdjMicroAmps: -1.0)
        }
        #expect(throws: CalculatorError.nonPositiveCapacitance) {
            _ = try Calculators.ne555Astable(r1: 1_000.0, r2: 10_000.0, capacitanceFarads: 0.0)
        }
        #expect(throws: CalculatorError.nonFiniteInput) {
            _ = try Calculators.ne555Astable(r1: .infinity, r2: 10_000.0, capacitanceFarads: 1e-6)
        }
    }
}
