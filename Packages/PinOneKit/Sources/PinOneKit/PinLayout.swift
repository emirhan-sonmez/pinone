import Foundation

public struct PinPoint: Sendable, Hashable {
    public let x: Double
    public let y: Double

    public init(x: Double, y: Double) {
        self.x = x
        self.y = y
    }
}

public struct PinSize: Sendable, Hashable {
    public let width: Double
    public let height: Double

    public init(width: Double, height: Double) {
        self.width = width
        self.height = height
    }
}

public struct PinRect: Sendable, Hashable {
    public let x: Double
    public let y: Double
    public let width: Double
    public let height: Double

    public var minX: Double { x }
    public var midX: Double { x + width * 0.5 }
    public var maxX: Double { x + width }
    public var minY: Double { y }
    public var midY: Double { y + height * 0.5 }
    public var maxY: Double { y + height }
    public var origin: PinPoint { PinPoint(x: x, y: y) }
    public var size: PinSize { PinSize(width: width, height: height) }

    public init(x: Double, y: Double, width: Double, height: Double) {
        self.x = x
        self.y = y
        self.width = width
        self.height = height
    }

    public func contains(_ point: PinPoint) -> Bool {
        point.x >= minX && point.x <= maxX && point.y >= minY && point.y <= maxY
    }
}

public enum PinSide: String, Sendable, Hashable {
    case left
    case right
    case top
    case bottom
    case center
}

public enum PinLabelAlignment: String, Sendable, Hashable {
    case leading
    case trailing
    case center
}

public enum ExposedPadStyle: String, Sendable, Hashable {
    case internalDashed
    case topTab
}

public struct PinPlacement: Sendable, Hashable, Identifiable {
    public let pinNumber: String
    public let pinName: String
    public let side: PinSide
    public let stubRect: PinRect
    public let numberAnchor: PinPoint
    public let labelAnchor: PinPoint
    public let labelAlignment: PinLabelAlignment
    public let labelRotationDegrees: Double
    public let hitRect: PinRect
    public let isBall: Bool

    public var id: String { "\(pinNumber)-\(pinName)" }

    public init(
        pinNumber: String,
        pinName: String,
        side: PinSide,
        stubRect: PinRect,
        numberAnchor: PinPoint,
        labelAnchor: PinPoint,
        labelAlignment: PinLabelAlignment,
        labelRotationDegrees: Double,
        hitRect: PinRect,
        isBall: Bool = false
    ) {
        self.pinNumber = pinNumber
        self.pinName = pinName
        self.side = side
        self.stubRect = stubRect
        self.numberAnchor = numberAnchor
        self.labelAnchor = labelAnchor
        self.labelAlignment = labelAlignment
        self.labelRotationDegrees = labelRotationDegrees
        self.hitRect = hitRect
        self.isBall = isBall
    }
}

public struct ExposedPadPlacement: Sendable, Hashable {
    public let rect: PinRect
    public let pinName: String
    public let style: ExposedPadStyle
    public let labelAnchor: PinPoint

    public init(rect: PinRect, pinName: String, style: ExposedPadStyle, labelAnchor: PinPoint) {
        self.rect = rect
        self.pinName = pinName
        self.style = style
        self.labelAnchor = labelAnchor
    }
}

public struct GridAxisLabel: Sendable, Hashable {
    public let text: String
    public let position: PinPoint
    public let isRow: Bool

    public init(text: String, position: PinPoint, isRow: Bool) {
        self.text = text
        self.position = position
        self.isRow = isRow
    }
}

public struct PinoutGeometry: Sendable, Hashable {
    public let bounds: PinRect
    public let bodyRect: PinRect
    public let pin1DotCenter: PinPoint
    public let pin1DotRadius: Double
    public let markingCenter: PinPoint
    public let pins: [PinPlacement]
    public let exposedPad: ExposedPadPlacement?
    public let gridAxisLabels: [GridAxisLabel]
    public let pinPitch: Double
    public let family: PackageFamily

    public var hasPin1Dot: Bool { pin1DotRadius > 0 }

    public init(
        bounds: PinRect,
        bodyRect: PinRect,
        pin1DotCenter: PinPoint,
        pin1DotRadius: Double,
        markingCenter: PinPoint,
        pins: [PinPlacement],
        exposedPad: ExposedPadPlacement?,
        gridAxisLabels: [GridAxisLabel],
        pinPitch: Double,
        family: PackageFamily
    ) {
        self.bounds = bounds
        self.bodyRect = bodyRect
        self.pin1DotCenter = pin1DotCenter
        self.pin1DotRadius = pin1DotRadius
        self.markingCenter = markingCenter
        self.pins = pins
        self.exposedPad = exposedPad
        self.gridAxisLabels = gridAxisLabels
        self.pinPitch = pinPitch
        self.family = family
    }
}

public enum PinLayout {
    public static func layout(for variant: PartVariant) -> PinoutGeometry {
        let raw: PinoutGeometry
        switch variant.package.family {
        case .dual:
            raw = buildDual(variant: variant)
        case .quad:
            raw = buildQuad(variant: variant)
        case .sot:
            raw = buildSOT(variant: variant)
        case .single:
            raw = buildSingle(variant: variant)
        case .grid:
            raw = buildGrid(variant: variant)
        }
        return normalize(raw)
    }

    private static func pinMap(for variant: PartVariant) -> [String: String] {
        var map: [String: String] = [:]
        map.reserveCapacity(variant.pins.count)
        for pin in variant.pins {
            map[pin.n] = pin.name
        }
        return map
    }

    private static func buildDual(variant: PartVariant) -> PinoutGeometry {
        let count = max(2, variant.package.count)
        let leftCount = (count + 1) / 2
        let rightCount = count - leftCount
        let rows = max(leftCount, rightCount)
        let lookup = pinMap(for: variant)

        let pitch = 1.0
        let verticalPad = 0.9
        let bodyHeight = Double(max(rows - 1, 1)) * pitch + verticalPad * 2.0
        let bodyWidth = max(3.6, min(6.2, Double(rows) * 0.48 + 2.2))
        let stubLength = 0.72
        let stubThickness = 0.34
        let labelSpace = max(3.2, bodyWidth * 0.72)

        let bodyX = labelSpace + stubLength
        let bodyY = 0.5
        let bodyRect = PinRect(x: bodyX, y: bodyY, width: bodyWidth, height: bodyHeight)

        var placements: [PinPlacement] = []
        placements.reserveCapacity(count)

        for index in 0..<leftCount {
            let number = "\(index + 1)"
            let name = lookup[number] ?? "P\(number)"
            let cy = bodyY + verticalPad + Double(index) * pitch
            let stub = PinRect(
                x: bodyX - stubLength,
                y: cy - stubThickness * 0.5,
                width: stubLength,
                height: stubThickness
            )
            let numberAnchor = PinPoint(x: bodyX + 0.52, y: cy)
            let labelAnchor = PinPoint(x: bodyX - stubLength - 0.24, y: cy)
            let hitRect = PinRect(
                x: 0.0,
                y: cy - pitch * 0.48,
                width: labelSpace + stubLength + 0.95,
                height: pitch * 0.96
            )
            placements.append(
                PinPlacement(
                    pinNumber: number,
                    pinName: name,
                    side: .left,
                    stubRect: stub,
                    numberAnchor: numberAnchor,
                    labelAnchor: labelAnchor,
                    labelAlignment: .trailing,
                    labelRotationDegrees: 0.0,
                    hitRect: hitRect
                )
            )
        }

        for index in 0..<rightCount {
            let number = "\(leftCount + index + 1)"
            let name = lookup[number] ?? "P\(number)"
            let rowFromTop = (rows - 1) - index
            let cy = bodyY + verticalPad + Double(rowFromTop) * pitch
            let stub = PinRect(
                x: bodyRect.maxX,
                y: cy - stubThickness * 0.5,
                width: stubLength,
                height: stubThickness
            )
            let numberAnchor = PinPoint(x: bodyRect.maxX - 0.52, y: cy)
            let labelAnchor = PinPoint(x: bodyRect.maxX + stubLength + 0.24, y: cy)
            let hitRect = PinRect(
                x: bodyRect.maxX - 0.95,
                y: cy - pitch * 0.48,
                width: labelSpace + stubLength + 0.95,
                height: pitch * 0.96
            )
            placements.append(
                PinPlacement(
                    pinNumber: number,
                    pinName: name,
                    side: .right,
                    stubRect: stub,
                    numberAnchor: numberAnchor,
                    labelAnchor: labelAnchor,
                    labelAlignment: .leading,
                    labelRotationDegrees: 0.0,
                    hitRect: hitRect
                )
            )
        }

        let exposedPad: ExposedPadPlacement?
        if let padName = variant.package.exposedPad {
            let insetX = min(bodyWidth * 0.26, 1.15)
            let insetY = min(bodyHeight * 0.20, 0.72)
            let padRect = PinRect(
                x: bodyRect.minX + insetX,
                y: bodyRect.minY + insetY,
                width: max(0.8, bodyWidth - insetX * 2.0),
                height: max(0.8, bodyHeight - insetY * 2.0)
            )
            exposedPad = ExposedPadPlacement(
                rect: padRect,
                pinName: padName,
                style: .internalDashed,
                labelAnchor: PinPoint(x: padRect.midX, y: padRect.maxY - 0.32)
            )
        } else {
            exposedPad = nil
        }

        let totalWidth = bodyRect.maxX + stubLength + labelSpace
        let totalHeight = bodyRect.maxY + 0.5
        let bounds = PinRect(x: 0.0, y: 0.0, width: totalWidth, height: totalHeight)
        let dotCenter = PinPoint(x: bodyRect.minX + 0.46, y: bodyRect.minY + 0.38)

        return PinoutGeometry(
            bounds: bounds,
            bodyRect: bodyRect,
            pin1DotCenter: dotCenter,
            pin1DotRadius: 0.14,
            markingCenter: PinPoint(x: bodyRect.midX, y: bodyRect.midY),
            pins: placements,
            exposedPad: exposedPad,
            gridAxisLabels: [],
            pinPitch: pitch,
            family: variant.package.family
        )
    }

    private static func buildSOT(variant: PartVariant) -> PinoutGeometry {
        let count = variant.package.count
        if count != 3 && count != 5 {
            return buildDual(variant: variant)
        }

        let lookup = pinMap(for: variant)
        let pitch = 1.0
        let bodyWidth = count == 3 ? 3.2 : 3.5
        let bodyHeight = count == 3 ? 3.2 : 3.8
        let stubLength = 0.72
        let stubThickness = 0.34
        let labelSpace = 3.1

        let bodyX = labelSpace + stubLength
        let bodyY = 0.5
        let bodyRect = PinRect(x: bodyX, y: bodyY, width: bodyWidth, height: bodyHeight)

        var placements: [PinPlacement] = []

        func appendLeft(number: String, cy: Double) {
            let name = lookup[number] ?? "P\(number)"
            let stub = PinRect(
                x: bodyX - stubLength,
                y: cy - stubThickness * 0.5,
                width: stubLength,
                height: stubThickness
            )
            placements.append(
                PinPlacement(
                    pinNumber: number,
                    pinName: name,
                    side: .left,
                    stubRect: stub,
                    numberAnchor: PinPoint(x: bodyX + 0.5, y: cy),
                    labelAnchor: PinPoint(x: bodyX - stubLength - 0.24, y: cy),
                    labelAlignment: .trailing,
                    labelRotationDegrees: 0.0,
                    hitRect: PinRect(x: 0.0, y: cy - 0.48, width: labelSpace + stubLength + 0.9, height: 0.96)
                )
            )
        }

        func appendRight(number: String, cy: Double) {
            let name = lookup[number] ?? "P\(number)"
            let stub = PinRect(
                x: bodyRect.maxX,
                y: cy - stubThickness * 0.5,
                width: stubLength,
                height: stubThickness
            )
            placements.append(
                PinPlacement(
                    pinNumber: number,
                    pinName: name,
                    side: .right,
                    stubRect: stub,
                    numberAnchor: PinPoint(x: bodyRect.maxX - 0.5, y: cy),
                    labelAnchor: PinPoint(x: bodyRect.maxX + stubLength + 0.24, y: cy),
                    labelAlignment: .leading,
                    labelRotationDegrees: 0.0,
                    hitRect: PinRect(x: bodyRect.maxX - 0.9, y: cy - 0.48, width: labelSpace + stubLength + 0.9, height: 0.96)
                )
            )
        }

        if count == 3 {
            let topY = bodyY + 0.85
            let bottomY = bodyRect.maxY - 0.85
            appendLeft(number: "1", cy: topY)
            appendLeft(number: "2", cy: bottomY)
            appendRight(number: "3", cy: bodyRect.midY)
        } else {
            let topY = bodyY + 0.9
            let midY = bodyRect.midY
            let bottomY = bodyRect.maxY - 0.9
            appendLeft(number: "1", cy: topY)
            appendLeft(number: "2", cy: midY)
            appendLeft(number: "3", cy: bottomY)
            appendRight(number: "4", cy: bottomY)
            appendRight(number: "5", cy: topY)
        }

        let totalWidth = bodyRect.maxX + stubLength + labelSpace
        let totalHeight = bodyRect.maxY + 0.5
        let bounds = PinRect(x: 0.0, y: 0.0, width: totalWidth, height: totalHeight)

        return PinoutGeometry(
            bounds: bounds,
            bodyRect: bodyRect,
            pin1DotCenter: PinPoint(x: bodyRect.minX + 0.44, y: bodyRect.minY + 0.36),
            pin1DotRadius: 0.14,
            markingCenter: PinPoint(x: bodyRect.midX, y: bodyRect.midY),
            pins: placements,
            exposedPad: nil,
            gridAxisLabels: [],
            pinPitch: pitch,
            family: .sot
        )
    }

    private static func buildQuad(variant: PartVariant) -> PinoutGeometry {
        let count = max(4, variant.package.count)
        let perSide = max(1, (count + 3) / 4)
        let leftCount = min(perSide, count)
        let bottomCount = min(perSide, max(0, count - leftCount))
        let rightCount = min(perSide, max(0, count - leftCount - bottomCount))
        let topCount = max(0, count - leftCount - bottomCount - rightCount)
        let lookup = pinMap(for: variant)

        let pitch = 1.0
        let cornerMargin = 1.7
        let bodySide = Double(max(perSide - 1, 1)) * pitch + cornerMargin * 2.0
        let stubLength = 0.8
        let stubThickness = 0.38
        let labelSpace = max(3.6, bodySide * 0.34)
        let numberInset = 0.72
        let labelGap = 0.24

        let bodyX = labelSpace + stubLength
        let bodyY = labelSpace + stubLength
        let bodyRect = PinRect(x: bodyX, y: bodyY, width: bodySide, height: bodySide)

        var placements: [PinPlacement] = []
        placements.reserveCapacity(count)

        for i in 0..<leftCount {
            let number = "\(i + 1)"
            let name = lookup[number] ?? "P\(number)"
            let cy = bodyY + cornerMargin + Double(i) * pitch
            let stub = PinRect(x: bodyX - stubLength, y: cy - stubThickness * 0.5, width: stubLength, height: stubThickness)
            placements.append(
                PinPlacement(
                    pinNumber: number,
                    pinName: name,
                    side: .left,
                    stubRect: stub,
                    numberAnchor: PinPoint(x: bodyX + numberInset, y: cy),
                    labelAnchor: PinPoint(x: bodyX - stubLength - labelGap, y: cy),
                    labelAlignment: .trailing,
                    labelRotationDegrees: 0.0,
                    hitRect: PinRect(x: 0.0, y: cy - pitch * 0.48, width: labelSpace + stubLength + numberInset + 0.35, height: pitch * 0.96)
                )
            )
        }

        for i in 0..<bottomCount {
            let number = "\(leftCount + i + 1)"
            let name = lookup[number] ?? "P\(number)"
            let cx = bodyX + cornerMargin + Double(i) * pitch
            let stub = PinRect(x: cx - stubThickness * 0.5, y: bodyRect.maxY, width: stubThickness, height: stubLength)
            placements.append(
                PinPlacement(
                    pinNumber: number,
                    pinName: name,
                    side: .bottom,
                    stubRect: stub,
                    numberAnchor: PinPoint(x: cx, y: bodyRect.maxY - numberInset),
                    labelAnchor: PinPoint(x: cx, y: bodyRect.maxY + stubLength + labelGap),
                    labelAlignment: .trailing,
                    labelRotationDegrees: -90.0,
                    hitRect: PinRect(x: cx - pitch * 0.48, y: bodyRect.maxY - numberInset - 0.35, width: pitch * 0.96, height: labelSpace + stubLength + numberInset + 0.35)
                )
            )
        }

        for i in 0..<rightCount {
            let number = "\(leftCount + bottomCount + i + 1)"
            let name = lookup[number] ?? "P\(number)"
            let cy = bodyRect.maxY - cornerMargin - Double(i) * pitch
            let stub = PinRect(x: bodyRect.maxX, y: cy - stubThickness * 0.5, width: stubLength, height: stubThickness)
            placements.append(
                PinPlacement(
                    pinNumber: number,
                    pinName: name,
                    side: .right,
                    stubRect: stub,
                    numberAnchor: PinPoint(x: bodyRect.maxX - numberInset, y: cy),
                    labelAnchor: PinPoint(x: bodyRect.maxX + stubLength + labelGap, y: cy),
                    labelAlignment: .leading,
                    labelRotationDegrees: 0.0,
                    hitRect: PinRect(x: bodyRect.maxX - numberInset - 0.35, y: cy - pitch * 0.48, width: labelSpace + stubLength + numberInset + 0.35, height: pitch * 0.96)
                )
            )
        }

        for i in 0..<topCount {
            let number = "\(leftCount + bottomCount + rightCount + i + 1)"
            let name = lookup[number] ?? "P\(number)"
            let cx = bodyRect.maxX - cornerMargin - Double(i) * pitch
            let stub = PinRect(x: cx - stubThickness * 0.5, y: bodyY - stubLength, width: stubThickness, height: stubLength)
            placements.append(
                PinPlacement(
                    pinNumber: number,
                    pinName: name,
                    side: .top,
                    stubRect: stub,
                    numberAnchor: PinPoint(x: cx, y: bodyY + numberInset),
                    labelAnchor: PinPoint(x: cx, y: bodyY - stubLength - labelGap),
                    labelAlignment: .leading,
                    labelRotationDegrees: -90.0,
                    hitRect: PinRect(x: cx - pitch * 0.48, y: 0.0, width: pitch * 0.96, height: labelSpace + stubLength + numberInset + 0.35)
                )
            )
        }

        let exposedPad: ExposedPadPlacement?
        if let padName = variant.package.exposedPad {
            let inset = max(1.8, bodySide * 0.24)
            let padRect = PinRect(
                x: bodyRect.minX + inset,
                y: bodyRect.minY + inset,
                width: max(1.0, bodySide - inset * 2.0),
                height: max(1.0, bodySide - inset * 2.0)
            )
            exposedPad = ExposedPadPlacement(
                rect: padRect,
                pinName: padName,
                style: .internalDashed,
                labelAnchor: PinPoint(x: padRect.midX, y: padRect.maxY - 0.4)
            )
        } else {
            exposedPad = nil
        }

        let totalSpan = bodyRect.maxX + stubLength + labelSpace
        let bounds = PinRect(x: 0.0, y: 0.0, width: totalSpan, height: totalSpan)
        let dotCenter = PinPoint(x: bodyRect.minX + 0.8, y: bodyRect.minY + 0.8)

        return PinoutGeometry(
            bounds: bounds,
            bodyRect: bodyRect,
            pin1DotCenter: dotCenter,
            pin1DotRadius: max(0.22, bodySide * 0.024),
            markingCenter: PinPoint(x: bodyRect.midX, y: bodyRect.midY),
            pins: placements,
            exposedPad: exposedPad,
            gridAxisLabels: [],
            pinPitch: pitch,
            family: .quad
        )
    }

    private static func buildSingle(variant: PartVariant) -> PinoutGeometry {
        let count = max(1, variant.package.count)
        let lookup = pinMap(for: variant)

        let pitch = 1.0
        let sideMargin = 1.0
        let bodyWidth = max(3.6, Double(max(count - 1, 1)) * pitch + sideMargin * 2.0)
        let bodyHeight = 2.8
        let stubLength = 1.1
        let stubThickness = 0.34
        let labelSpace = 2.6
        let hasTab = variant.package.exposedPad != nil
        let tabHeight = hasTab ? 1.5 : 0.0
        let topPad = hasTab ? 0.95 : 0.6

        let bodyX = 0.7
        let bodyY = topPad + tabHeight
        let bodyRect = PinRect(x: bodyX, y: bodyY, width: bodyWidth, height: bodyHeight)

        let pinSpan = Double(max(count - 1, 0)) * pitch
        let startX = bodyRect.midX - pinSpan * 0.5

        var placements: [PinPlacement] = []
        placements.reserveCapacity(count)

        for i in 0..<count {
            let number = "\(i + 1)"
            let name = lookup[number] ?? "P\(number)"
            let cx = startX + Double(i) * pitch
            let stub = PinRect(
                x: cx - stubThickness * 0.5,
                y: bodyRect.maxY,
                width: stubThickness,
                height: stubLength
            )
            placements.append(
                PinPlacement(
                    pinNumber: number,
                    pinName: name,
                    side: .bottom,
                    stubRect: stub,
                    numberAnchor: PinPoint(x: cx, y: bodyRect.maxY - 0.52),
                    labelAnchor: PinPoint(x: cx, y: bodyRect.maxY + stubLength + 0.24),
                    labelAlignment: .trailing,
                    labelRotationDegrees: -90.0,
                    hitRect: PinRect(
                        x: cx - pitch * 0.48,
                        y: bodyRect.maxY - 0.85,
                        width: pitch * 0.96,
                        height: stubLength + labelSpace + 0.85
                    )
                )
            )
        }

        let exposedPad: ExposedPadPlacement?
        if let padName = variant.package.exposedPad {
            let tabWidth = bodyWidth * 0.74
            let tabRect = PinRect(
                x: bodyRect.midX - tabWidth * 0.5,
                y: bodyRect.minY - tabHeight,
                width: tabWidth,
                height: tabHeight
            )
            exposedPad = ExposedPadPlacement(
                rect: tabRect,
                pinName: padName,
                style: .topTab,
                labelAnchor: PinPoint(x: tabRect.midX, y: tabRect.minY - 0.34)
            )
        } else {
            exposedPad = nil
        }

        let totalWidth = bodyRect.maxX + 0.7
        let totalHeight = bodyRect.maxY + stubLength + labelSpace
        let bounds = PinRect(x: 0.0, y: 0.0, width: totalWidth, height: totalHeight)

        return PinoutGeometry(
            bounds: bounds,
            bodyRect: bodyRect,
            pin1DotCenter: PinPoint(x: bodyRect.minX + 0.52, y: bodyRect.minY + 0.52),
            pin1DotRadius: 0.0,
            markingCenter: PinPoint(x: bodyRect.midX, y: bodyRect.minY + bodyHeight * 0.44),
            pins: placements,
            exposedPad: exposedPad,
            gridAxisLabels: [],
            pinPitch: pitch,
            family: .single
        )
    }

    private static func buildGrid(variant: PartVariant) -> PinoutGeometry {
        let jedecRows = ["A", "B", "C", "D", "E", "F", "G", "H", "J", "K", "L", "M", "N", "P", "R", "T", "U", "V", "W", "Y"]

        var parsedPins: [(pin: VariantPin, row: String, col: Int)] = []
        var rowSet: Set<String> = []
        var colSet: Set<Int> = []

        for pin in variant.pins {
            let (row, col) = splitGridCoordinate(pin.n)
            parsedPins.append((pin, row, col))
            rowSet.insert(row)
            colSet.insert(col)
        }

        var rows = rowSet.sorted { lhs, rhs in
            if lhs.count != rhs.count { return lhs.count < rhs.count }
            return lhs < rhs
        }
        var cols = colSet.sorted()

        if let declaredGrid = variant.package.grid, declaredGrid.count == 2 {
            let expectedRows = declaredGrid[0]
            let expectedCols = declaredGrid[1]
            if rows.count < expectedRows {
                for idx in 0..<expectedRows {
                    let letter = idx < jedecRows.count ? jedecRows[idx] : "R\(idx + 1)"
                    if !rowSet.contains(letter) {
                        rowSet.insert(letter)
                    }
                }
                rows = rowSet.sorted { lhs, rhs in
                    if lhs.count != rhs.count { return lhs.count < rhs.count }
                    return lhs < rhs
                }
            }
            if cols.count < expectedCols {
                for c in 1...expectedCols {
                    colSet.insert(c)
                }
                cols = colSet.sorted()
            }
        }

        if rows.isEmpty { rows = ["A"] }
        if cols.isEmpty { cols = [1] }

        var rowIndexMap: [String: Int] = [:]
        for (idx, r) in rows.enumerated() { rowIndexMap[r] = idx }
        var colIndexMap: [Int: Int] = [:]
        for (idx, c) in cols.enumerated() { colIndexMap[c] = idx }

        let pitch = 1.0
        let ballRadius = 0.36
        let bodyPad = 0.68
        let axisMargin = 0.95

        let bodyWidth = Double(max(cols.count - 1, 0)) * pitch + bodyPad * 2.0
        let bodyHeight = Double(max(rows.count - 1, 0)) * pitch + bodyPad * 2.0
        let bodyX = axisMargin
        let bodyY = axisMargin
        let bodyRect = PinRect(x: bodyX, y: bodyY, width: bodyWidth, height: bodyHeight)

        var placements: [PinPlacement] = []
        placements.reserveCapacity(parsedPins.count)

        for item in parsedPins {
            let rIdx = rowIndexMap[item.row] ?? 0
            let cIdx = colIndexMap[item.col] ?? 0
            let cx = bodyX + bodyPad + Double(cIdx) * pitch
            let cy = bodyY + bodyPad + Double(rIdx) * pitch
            let ballRect = PinRect(
                x: cx - ballRadius,
                y: cy - ballRadius,
                width: ballRadius * 2.0,
                height: ballRadius * 2.0
            )
            let hitRect = PinRect(
                x: cx - pitch * 0.48,
                y: cy - pitch * 0.48,
                width: pitch * 0.96,
                height: pitch * 0.96
            )
            placements.append(
                PinPlacement(
                    pinNumber: item.pin.n,
                    pinName: item.pin.name,
                    side: .center,
                    stubRect: ballRect,
                    numberAnchor: PinPoint(x: cx, y: cy - ballRadius * 0.32),
                    labelAnchor: PinPoint(x: cx, y: cy + ballRadius * 0.12),
                    labelAlignment: .center,
                    labelRotationDegrees: 0.0,
                    hitRect: hitRect,
                    isBall: true
                )
            )
        }

        var axisLabels: [GridAxisLabel] = []
        for (rIdx, rowLabel) in rows.enumerated() {
            let cy = bodyY + bodyPad + Double(rIdx) * pitch
            axisLabels.append(GridAxisLabel(text: rowLabel, position: PinPoint(x: bodyX - 0.42, y: cy), isRow: true))
        }
        for (cIdx, colNum) in cols.enumerated() {
            let cx = bodyX + bodyPad + Double(cIdx) * pitch
            axisLabels.append(GridAxisLabel(text: "\(colNum)", position: PinPoint(x: cx, y: bodyY - 0.42), isRow: false))
        }

        let totalWidth = bodyRect.maxX + 0.45
        let totalHeight = bodyRect.maxY + 0.45
        let bounds = PinRect(x: 0.0, y: 0.0, width: totalWidth, height: totalHeight)

        return PinoutGeometry(
            bounds: bounds,
            bodyRect: bodyRect,
            pin1DotCenter: PinPoint(x: bodyRect.minX + 0.24, y: bodyRect.minY + 0.24),
            pin1DotRadius: 0.1,
            markingCenter: PinPoint(x: bodyRect.midX, y: bodyRect.maxY - 0.2),
            pins: placements,
            exposedPad: nil,
            gridAxisLabels: axisLabels,
            pinPitch: pitch,
            family: .grid
        )
    }

    private static func splitGridCoordinate(_ coord: String) -> (String, Int) {
        var letters = ""
        var digits = ""
        for ch in coord {
            if ch.isLetter {
                letters.append(ch)
            } else if ch.isNumber {
                digits.append(ch)
            }
        }
        return (letters.isEmpty ? "A" : letters, Int(digits) ?? 1)
    }

    private static func normalize(_ raw: PinoutGeometry) -> PinoutGeometry {
        let scaleDivisor = max(raw.bounds.width, raw.bounds.height)
        guard scaleDivisor > 0 else { return raw }
        let s = 1.0 / scaleDivisor
        let ox = raw.bounds.x
        let oy = raw.bounds.y

        func scalePoint(_ p: PinPoint) -> PinPoint {
            PinPoint(x: (p.x - ox) * s, y: (p.y - oy) * s)
        }

        func scaleRect(_ r: PinRect) -> PinRect {
            PinRect(x: (r.x - ox) * s, y: (r.y - oy) * s, width: r.width * s, height: r.height * s)
        }

        let normPins = raw.pins.map { pin in
            PinPlacement(
                pinNumber: pin.pinNumber,
                pinName: pin.pinName,
                side: pin.side,
                stubRect: scaleRect(pin.stubRect),
                numberAnchor: scalePoint(pin.numberAnchor),
                labelAnchor: scalePoint(pin.labelAnchor),
                labelAlignment: pin.labelAlignment,
                labelRotationDegrees: pin.labelRotationDegrees,
                hitRect: scaleRect(pin.hitRect),
                isBall: pin.isBall
            )
        }

        let normPad = raw.exposedPad.map { pad in
            ExposedPadPlacement(
                rect: scaleRect(pad.rect),
                pinName: pad.pinName,
                style: pad.style,
                labelAnchor: scalePoint(pad.labelAnchor)
            )
        }

        let normAxis = raw.gridAxisLabels.map { label in
            GridAxisLabel(text: label.text, position: scalePoint(label.position), isRow: label.isRow)
        }

        return PinoutGeometry(
            bounds: PinRect(x: 0.0, y: 0.0, width: raw.bounds.width * s, height: raw.bounds.height * s),
            bodyRect: scaleRect(raw.bodyRect),
            pin1DotCenter: scalePoint(raw.pin1DotCenter),
            pin1DotRadius: raw.pin1DotRadius * s,
            markingCenter: scalePoint(raw.markingCenter),
            pins: normPins,
            exposedPad: normPad,
            gridAxisLabels: normAxis,
            pinPitch: raw.pinPitch * s,
            family: raw.family
        )
    }
}
