import Foundation
import Testing
@testable import PinOneKit

@Suite("PinLayout")
struct PinLayoutTests {
    @Test("Dual package orders left downward and right upward with exposed pad")
    func dualLayout() {
        let variant = PartVariant(
            id: "udfn-6",
            label: "U-DFN2020-6",
            package: PackageSpec(family: .dual, name: "U-DFN2020-6", count: 6, exposedPad: "GND"),
            pins: [
                VariantPin(n: "1", name: "NC"),
                VariantPin(n: "2", name: "EN"),
                VariantPin(n: "3", name: "VIN"),
                VariantPin(n: "4", name: "LX"),
                VariantPin(n: "5", name: "GND"),
                VariantPin(n: "6", name: "FB")
            ]
        )

        let geo = PinLayout.layout(for: variant)
        #expect(geo.pins.count == 6)
        #expect(geo.bounds.x == 0.0)
        #expect(geo.bounds.y == 0.0)
        #expect(abs(max(geo.bounds.width, geo.bounds.height) - 1.0) < 1e-9)

        let byNum = Dictionary(uniqueKeysWithValues: geo.pins.map { ($0.pinNumber, $0) })
        #expect(byNum["1"]!.side == .left)
        #expect(byNum["2"]!.side == .left)
        #expect(byNum["3"]!.side == .left)
        #expect(byNum["1"]!.stubRect.midY < byNum["2"]!.stubRect.midY)
        #expect(byNum["2"]!.stubRect.midY < byNum["3"]!.stubRect.midY)

        #expect(byNum["4"]!.side == .right)
        #expect(byNum["5"]!.side == .right)
        #expect(byNum["6"]!.side == .right)
        #expect(byNum["4"]!.stubRect.midY > byNum["5"]!.stubRect.midY)
        #expect(byNum["5"]!.stubRect.midY > byNum["6"]!.stubRect.midY)
        #expect(abs(byNum["3"]!.stubRect.midY - byNum["4"]!.stubRect.midY) < 1e-9)
        #expect(abs(byNum["1"]!.stubRect.midY - byNum["6"]!.stubRect.midY) < 1e-9)

        #expect(geo.exposedPad?.style == .internalDashed)
        #expect(geo.exposedPad?.pinName == "GND")
    }

    @Test("SOT-23-3, SOT-23-5, and SOT-23-6 follow exact pin arrangements")
    func sotLayouts() {
        let sot3 = PartVariant(
            id: "sot23-3",
            label: "SOT-23-3",
            package: PackageSpec(family: .sot, name: "SOT-23-3", count: 3),
            pins: [
                VariantPin(n: "1", name: "G"),
                VariantPin(n: "2", name: "S"),
                VariantPin(n: "3", name: "D")
            ]
        )
        let geo3 = PinLayout.layout(for: sot3)
        let map3 = Dictionary(uniqueKeysWithValues: geo3.pins.map { ($0.pinNumber, $0) })
        #expect(map3["1"]!.side == .left)
        #expect(map3["2"]!.side == .left)
        #expect(map3["3"]!.side == .right)
        #expect(abs(map3["3"]!.stubRect.midY - geo3.bodyRect.midY) < 1e-9)

        let sot5 = PartVariant(
            id: "tsot25",
            label: "TSOT25",
            package: PackageSpec(family: .sot, name: "TSOT25", count: 5),
            pins: [
                VariantPin(n: "1", name: "EN"),
                VariantPin(n: "2", name: "GND"),
                VariantPin(n: "3", name: "LX"),
                VariantPin(n: "4", name: "VIN"),
                VariantPin(n: "5", name: "FB")
            ]
        )
        let geo5 = PinLayout.layout(for: sot5)
        let map5 = Dictionary(uniqueKeysWithValues: geo5.pins.map { ($0.pinNumber, $0) })
        #expect(map5["1"]!.side == .left)
        #expect(map5["2"]!.side == .left)
        #expect(map5["3"]!.side == .left)
        #expect(map5["4"]!.side == .right)
        #expect(map5["5"]!.side == .right)
        #expect(abs(map5["5"]!.stubRect.midY - map5["1"]!.stubRect.midY) < 1e-9)
        #expect(abs(map5["4"]!.stubRect.midY - map5["3"]!.stubRect.midY) < 1e-9)
        #expect(map5["5"]!.stubRect.midY < map5["4"]!.stubRect.midY)

        let sot6 = PartVariant(
            id: "sot23-6",
            label: "SOT-23-6",
            package: PackageSpec(family: .sot, name: "SOT-23-6", count: 6),
            pins: (1...6).map { VariantPin(n: "\($0)", name: "P\($0)") }
        )
        let geo6 = PinLayout.layout(for: sot6)
        let map6 = Dictionary(uniqueKeysWithValues: geo6.pins.map { ($0.pinNumber, $0) })
        #expect(map6["1"]!.side == .left)
        #expect(map6["3"]!.side == .left)
        #expect(map6["4"]!.side == .right)
        #expect(map6["6"]!.side == .right)
        #expect(map6["6"]!.stubRect.midY < map6["4"]!.stubRect.midY)
    }

    @Test("Quad package goes counter-clockwise from top-left with rotated top and bottom labels")
    func quadLayout() {
        let variant = PartVariant(
            id: "tqfp-32",
            label: "TQFP-32",
            package: PackageSpec(family: .quad, name: "TQFP-32", count: 32),
            pins: (1...32).map { VariantPin(n: "\($0)", name: "P\($0)") }
        )
        let geo = PinLayout.layout(for: variant)
        let byNum = Dictionary(uniqueKeysWithValues: geo.pins.map { ($0.pinNumber, $0) })

        #expect(byNum["1"]!.side == .left)
        #expect(byNum["8"]!.side == .left)
        #expect(byNum["1"]!.stubRect.midY < byNum["8"]!.stubRect.midY)

        #expect(byNum["9"]!.side == .bottom)
        #expect(byNum["16"]!.side == .bottom)
        #expect(byNum["9"]!.stubRect.midX < byNum["16"]!.stubRect.midX)
        #expect(byNum["9"]!.labelRotationDegrees == -90.0)
        #expect(byNum["9"]!.labelAlignment == .trailing)

        #expect(byNum["17"]!.side == .right)
        #expect(byNum["24"]!.side == .right)
        #expect(byNum["17"]!.stubRect.midY > byNum["24"]!.stubRect.midY)

        #expect(byNum["25"]!.side == .top)
        #expect(byNum["32"]!.side == .top)
        #expect(byNum["25"]!.stubRect.midX > byNum["32"]!.stubRect.midX)
        #expect(byNum["25"]!.labelRotationDegrees == -90.0)
        #expect(byNum["25"]!.labelAlignment == .leading)
    }

    @Test("Single package places pins along bottom and exposed pad as top tab")
    func singleLayout() {
        let variant = PartVariant(
            id: "to220",
            label: "TO-220",
            package: PackageSpec(family: .single, name: "TO-220", count: 3, exposedPad: "OUT"),
            pins: [
                VariantPin(n: "1", name: "ADJ"),
                VariantPin(n: "2", name: "OUT"),
                VariantPin(n: "3", name: "IN")
            ]
        )
        let geo = PinLayout.layout(for: variant)
        #expect(geo.pins.count == 3)
        #expect(geo.pins[0].side == .bottom)
        #expect(geo.pins[0].stubRect.midX < geo.pins[1].stubRect.midX)
        #expect(geo.pins[1].stubRect.midX < geo.pins[2].stubRect.midX)
        #expect(geo.pins[0].labelRotationDegrees == -90.0)
        #expect(geo.exposedPad?.style == .topTab)
        #expect(geo.exposedPad!.rect.maxY <= geo.bodyRect.minY + 1e-9)
        #expect(!geo.hasPin1Dot)
        #expect(geo.pin1DotRadius == 0.0)

        let to92 = PartVariant(
            id: "to92",
            label: "TO-92",
            package: PackageSpec(family: .single, name: "TO-92", count: 3),
            pins: [
                VariantPin(n: "1", name: "E"),
                VariantPin(n: "2", name: "B"),
                VariantPin(n: "3", name: "C")
            ]
        )
        let to92Geo = PinLayout.layout(for: to92)
        #expect(!to92Geo.hasPin1Dot)
        #expect(to92Geo.exposedPad == nil)

        let sot223 = PartVariant(
            id: "sot223",
            label: "SOT-223",
            package: PackageSpec(family: .single, name: "SOT-223", count: 3, exposedPad: "OUT"),
            pins: [
                VariantPin(n: "1", name: "ADJ"),
                VariantPin(n: "2", name: "OUT"),
                VariantPin(n: "3", name: "IN")
            ]
        )
        let sot223Geo = PinLayout.layout(for: sot223)
        #expect(!sot223Geo.hasPin1Dot)
        #expect(sot223Geo.exposedPad?.style == .topTab)
    }

    @Test("Grid package places balls with row and column axis labels")
    func gridLayout() {
        let variant = PartVariant(
            id: "wlcsp-4",
            label: "WLCSP-4",
            package: PackageSpec(family: .grid, name: "WLCSP-4", count: 4, grid: [2, 2]),
            pins: [
                VariantPin(n: "A1", name: "IN"),
                VariantPin(n: "A2", name: "EN"),
                VariantPin(n: "B1", name: "OUT"),
                VariantPin(n: "B2", name: "GND")
            ]
        )
        let geo = PinLayout.layout(for: variant)
        let allBalls = geo.pins.allSatisfy(\.isBall)
        #expect(geo.pins.count == 4)
        #expect(allBalls)
        #expect(geo.gridAxisLabels.filter(\.isRow).map(\.text) == ["A", "B"])
        #expect(geo.gridAxisLabels.filter { !$0.isRow }.map(\.text) == ["1", "2"])

        let byNum = Dictionary(uniqueKeysWithValues: geo.pins.map { ($0.pinNumber, $0) })
        #expect(byNum["A1"]!.stubRect.midX < byNum["A2"]!.stubRect.midX)
        #expect(byNum["A1"]!.stubRect.midY < byNum["B1"]!.stubRect.midY)
    }
}
