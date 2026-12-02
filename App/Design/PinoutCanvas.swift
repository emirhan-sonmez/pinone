import SwiftUI
import UIKit
import PinOneKit

enum PinoutCanvasStyle: Sendable {
    case compact
    case detail
}

struct PinoutCanvas: View {
    let variant: PartVariant
    let partName: String
    let pinDefinitions: [String: PinInfo]
    let style: PinoutCanvasStyle
    let selectedPinName: String?
    let onSelectPin: ((String) -> Void)?

    private let geometry: PinoutGeometry

    init(
        variant: PartVariant,
        partName: String,
        pinDefinitions: [String: PinInfo],
        style: PinoutCanvasStyle,
        selectedPinName: String? = nil,
        onSelectPin: ((String) -> Void)? = nil
    ) {
        self.variant = variant
        self.partName = partName
        self.pinDefinitions = pinDefinitions
        self.style = style
        self.selectedPinName = selectedPinName
        self.onSelectPin = onSelectPin
        self.geometry = PinLayout.layout(for: variant)
    }

    var body: some View {
        GeometryReader { proxy in
            let transform = CanvasTransform(size: proxy.size, bounds: geometry.bounds, padding: style == .detail ? 10 : 6)
            ZStack {
                Canvas { context, _ in
                    drawPinout(in: &context, transform: transform)
                }

                if style == .detail, let onSelectPin {
                    Color.clear
                        .contentShape(Rectangle())
                        .gesture(
                            SpatialTapGesture()
                                .onEnded { value in
                                    handleTap(at: value.location, transform: transform, onSelectPin: onSelectPin)
                                }
                        )
                        .accessibilityHidden(true)

                    accessibilityPinTargets(transform: transform, onSelectPin: onSelectPin)
                }
            }
        }
    }

    private func handleTap(at location: CGPoint, transform: CanvasTransform, onSelectPin: (String) -> Void) {
        let layoutPoint = transform.inversePoint(location)

        if let hitPin = geometry.pins.first(where: { $0.hitRect.contains(layoutPoint) }) {
            triggerSelectionHaptic()
            onSelectPin(hitPin.pinName)
            return
        }

        if let pad = geometry.exposedPad, pad.rect.contains(layoutPoint) {
            triggerSelectionHaptic()
            onSelectPin(pad.pinName)
            return
        }

        var closestName: String?
        var closestDistanceSq: CGFloat = 34.0 * 34.0

        for pin in geometry.pins {
            let stubCenter = transform.point(PinPoint(x: pin.stubRect.midX, y: pin.stubRect.midY))
            let labelPos = transform.point(pin.labelAnchor)
            let dStub = distanceSquared(location, stubCenter)
            let dLabel = distanceSquared(location, labelPos)
            let bestPinDist = min(dStub, dLabel)
            if bestPinDist < closestDistanceSq {
                closestDistanceSq = bestPinDist
                closestName = pin.pinName
            }
        }

        if let pad = geometry.exposedPad {
            let padCenter = transform.point(PinPoint(x: pad.rect.midX, y: pad.rect.midY))
            let dPad = distanceSquared(location, padCenter)
            if dPad < closestDistanceSq {
                closestDistanceSq = dPad
                closestName = pad.pinName
            }
        }

        if let closestName {
            triggerSelectionHaptic()
            onSelectPin(closestName)
        }
    }

    private func distanceSquared(_ a: CGPoint, _ b: CGPoint) -> CGFloat {
        let dx = a.x - b.x
        let dy = a.y - b.y
        return dx * dx + dy * dy
    }

    private func triggerSelectionHaptic() {
        let generator = UISelectionFeedbackGenerator()
        generator.prepare()
        generator.selectionChanged()
    }

    @ViewBuilder
    private func accessibilityPinTargets(transform: CanvasTransform, onSelectPin: @escaping (String) -> Void) -> some View {
        ForEach(geometry.pins) { pin in
            let rect = transform.rect(pin.hitRect)
            let pinType = pinDefinitions[pin.pinName]?.type.rawValue ?? "other"
            let isSelected = selectedPinName == pin.pinName
            Color.clear
                .frame(width: max(rect.width, 22), height: max(rect.height, 22))
                .position(x: rect.midX, y: rect.midY)
                .accessibilityElement(children: .ignore)
                .accessibilityLabel("Pin \(pin.pinNumber), \(pin.pinName), \(pinType)")
                .accessibilityAddTraits(isSelected ? [.isButton, .isSelected] : .isButton)
                .accessibilityAction {
                    triggerSelectionHaptic()
                    onSelectPin(pin.pinName)
                }
        }

        if let pad = geometry.exposedPad {
            let rect = transform.rect(pad.rect)
            let pinType = pinDefinitions[pad.pinName]?.type.rawValue ?? "other"
            let isSelected = selectedPinName == pad.pinName
            Color.clear
                .frame(width: max(rect.width, 28), height: max(rect.height, 28))
                .position(x: rect.midX, y: rect.midY)
                .accessibilityElement(children: .ignore)
                .accessibilityLabel("Tab, \(pad.pinName), \(pinType)")
                .accessibilityAddTraits(isSelected ? [.isButton, .isSelected] : .isButton)
                .accessibilityAction {
                    triggerSelectionHaptic()
                    onSelectPin(pad.pinName)
                }
        }
    }

    private func drawPinout(in context: inout GraphicsContext, transform: CanvasTransform) {
        let isDetail = style == .detail
        let isCompactOutlineOnly = !isDetail && geometry.pins.count > 32
        let showCompactLabels = !isDetail && !isCompactOutlineOnly
        let bodyRect = transform.rect(geometry.bodyRect)
        let pitchPx = CGFloat(geometry.pinPitch) * transform.scale
        let strokeWidth: CGFloat = isDetail ? 1.8 : 1.25

        if let pad = geometry.exposedPad, pad.style == .topTab {
            drawTopTab(pad, in: &context, transform: transform, strokeWidth: strokeWidth, pitchPx: pitchPx)
        }

        let bodyCorner = min(bodyRect.width, bodyRect.height) * (geometry.family == .quad ? 0.03 : 0.045)
        let bodyPath = Path(roundedRect: bodyRect, cornerRadius: max(2, min(bodyCorner, isDetail ? 8 : 4)))
        context.fill(bodyPath, with: .color(Color(red: 0.03, green: 0.03, blue: 0.04)))
        context.stroke(bodyPath, with: .color(Palette.bodyOutline), lineWidth: strokeWidth)

        if let pad = geometry.exposedPad, pad.style == .internalDashed {
            drawInternalPad(pad, in: &context, transform: transform, isDetail: isDetail, pitchPx: pitchPx)
        }

        drawPin1Dot(in: &context, transform: transform)

        if isDetail && geometry.family != .grid {
            drawMarking(in: &context, transform: transform, bodyRect: bodyRect)
        }

        if isCompactOutlineOnly {
            drawCompactPinCount(in: &context, bodyRect: bodyRect)
        }

        if isDetail && !geometry.gridAxisLabels.isEmpty {
            drawGridAxisLabels(in: &context, transform: transform, pitchPx: pitchPx)
        }

        let numberFontSize = computeNumberFontSize(pitchPx: pitchPx)
        let labelFontSize = isDetail ? computeLabelFontSize(pitchPx: pitchPx) : computeCompactLabelFontSize(pitchPx: pitchPx)

        for pin in geometry.pins {
            let isSelected = isDetail && selectedPinName == pin.pinName
            let stubRect = transform.rect(pin.stubRect)

            if pin.isBall {
                drawGridBall(
                    pin: pin,
                    ballRect: stubRect,
                    isSelected: isSelected,
                    isDetail: isDetail,
                    showCompactLabel: showCompactLabels,
                    in: &context
                )
            } else {
                drawPinStub(stubRect: stubRect, isSelected: isSelected, in: &context)
                if isDetail {
                    drawPinNumber(
                        pin: pin,
                        isSelected: isSelected,
                        fontSize: numberFontSize,
                        transform: transform,
                        in: &context
                    )
                }
                if isDetail || showCompactLabels {
                    drawPinLabel(
                        pin: pin,
                        isSelected: isSelected,
                        fontSize: labelFontSize,
                        isDetail: isDetail,
                        transform: transform,
                        in: &context
                    )
                }
            }
        }
    }

    private func drawTopTab(
        _ pad: ExposedPadPlacement,
        in context: inout GraphicsContext,
        transform: CanvasTransform,
        strokeWidth: CGFloat,
        pitchPx: CGFloat
    ) {
        let tabRect = transform.rect(pad.rect)
        let isSelected = style == .detail && selectedPinName == pad.pinName
        let corner = min(tabRect.width, tabRect.height) * 0.14
        let tabPath = Path(roundedRect: tabRect, cornerRadius: max(2, corner))

        context.fill(tabPath, with: .color(isSelected ? Palette.neonRedSoft : Color.white.opacity(0.05)))
        context.stroke(
            tabPath,
            with: .color(isSelected ? Palette.neonRed : Palette.bodyOutline.opacity(0.85)),
            lineWidth: strokeWidth
        )

        if variant.package.name.uppercased().contains("TO-220") {
            let holeRadius = min(tabRect.width, tabRect.height) * 0.24
            let holeRect = CGRect(
                x: tabRect.midX - holeRadius,
                y: tabRect.midY - holeRadius,
                width: holeRadius * 2,
                height: holeRadius * 2
            )
            let holePath = Path(ellipseIn: holeRect)
            context.fill(holePath, with: .color(Palette.background))
            context.stroke(holePath, with: .color(Palette.bodyOutline.opacity(0.7)), lineWidth: max(1.0, strokeWidth * 0.8))
        }

        if style == .detail {
            let labelPoint = transform.point(pad.labelAnchor)
            let fontSize = computeLabelFontSize(pitchPx: pitchPx)
            let text = Text("TAB: \(pad.pinName)")
                .font(.system(size: fontSize, weight: isSelected ? .bold : .semibold, design: .monospaced))
                .foregroundColor(isSelected ? Color(red: 1.0, green: 0.45, blue: 0.52) : Palette.neonRed)
            let resolved = context.resolve(text)
            context.drawLayer { layer in
                layer.addFilter(.shadow(color: Palette.neonRed.opacity(isSelected ? 0.95 : 0.55), radius: isSelected ? 7 : 3.5))
                layer.draw(resolved, at: labelPoint, anchor: .center)
            }
        }
    }

    private func drawInternalPad(
        _ pad: ExposedPadPlacement,
        in context: inout GraphicsContext,
        transform: CanvasTransform,
        isDetail: Bool,
        pitchPx: CGFloat
    ) {
        let padRect = transform.rect(pad.rect)
        let isSelected = isDetail && selectedPinName == pad.pinName
        let padPath = Path(roundedRect: padRect, cornerRadius: 2)
        context.fill(padPath, with: .color(isSelected ? Palette.neonRedSoft : Color.white.opacity(0.04)))
        context.stroke(
            padPath,
            with: .color(isSelected ? Palette.neonRed : Color.white.opacity(0.45)),
            style: StrokeStyle(lineWidth: isDetail ? 1.2 : 0.8, dash: isDetail ? [4, 3] : [2, 2])
        )
        if isDetail {
            let labelPt = transform.point(pad.labelAnchor)
            let fontSize = max(7.5, min(11.0, pitchPx * 0.34))
            let text = Text("EP: \(pad.pinName)")
                .font(.system(size: fontSize, weight: .medium, design: .monospaced))
                .foregroundColor(isSelected ? Palette.neonRed : Palette.pinNumber)
            context.draw(context.resolve(text), at: labelPt, anchor: .center)
        }
    }

    private func drawPin1Dot(in context: inout GraphicsContext, transform: CanvasTransform) {
        guard geometry.family != .single, geometry.hasPin1Dot else { return }
        let center = transform.point(geometry.pin1DotCenter)
        let radius = max(style == .detail ? 2.6 : 1.4, CGFloat(geometry.pin1DotRadius) * transform.scale)
        let dotRect = CGRect(x: center.x - radius, y: center.y - radius, width: radius * 2, height: radius * 2)
        let pin1Selected = style == .detail && geometry.pins.first(where: { $0.pinNumber == "1" || $0.pinNumber == "A1" })?.pinName == selectedPinName
        context.fill(Path(ellipseIn: dotRect), with: .color(pin1Selected ? Palette.neonRed : Color.white))
    }

    private func drawCompactPinCount(in context: inout GraphicsContext, bodyRect: CGRect) {
        let label = "\(variant.package.count) PINS"
        let widthBased = (bodyRect.width * 0.78) / (CGFloat(label.count) * 0.62)
        let heightBased = bodyRect.height * 0.22
        let fontSize = max(8.0, min(13.0, min(widthBased, heightBased)))
        let text = Text(label)
            .font(.system(size: fontSize, weight: .semibold, design: .monospaced))
            .foregroundColor(Palette.secondaryText)
        context.draw(context.resolve(text), at: CGPoint(x: bodyRect.midX, y: bodyRect.midY), anchor: .center)
    }

    private func drawMarking(in context: inout GraphicsContext, transform: CanvasTransform, bodyRect: CGRect) {
        let markingText = variant.marking?.first ?? partName
        let maxChars = max(markingText.count, 3)
        let availableWidth = bodyRect.width * 0.62
        let widthBasedSize = availableWidth / (CGFloat(maxChars) * 0.64)
        let heightBasedSize = bodyRect.height * 0.14
        let fontSize = max(8.5, min(17.0, min(widthBasedSize, heightBasedSize)))
        let text = Text(markingText)
            .font(.system(size: fontSize, weight: .semibold, design: .monospaced))
            .foregroundColor(Palette.marking)
        let center = transform.point(geometry.markingCenter)
        context.draw(context.resolve(text), at: center, anchor: .center)
    }

    private func drawGridAxisLabels(in context: inout GraphicsContext, transform: CanvasTransform, pitchPx: CGFloat) {
        let fontSize = max(9.0, min(14.0, pitchPx * 0.24))
        for item in geometry.gridAxisLabels {
            let pt = transform.point(item.position)
            let text = Text(item.text)
                .font(.system(size: fontSize, weight: .semibold, design: .monospaced))
                .foregroundColor(Palette.pinNumber)
            context.draw(context.resolve(text), at: pt, anchor: .center)
        }
    }

    private func drawPinStub(stubRect: CGRect, isSelected: Bool, in context: inout GraphicsContext) {
        let corner = min(stubRect.width, stubRect.height) * 0.18
        let path = Path(roundedRect: stubRect, cornerRadius: max(0.8, min(corner, 2.0)))
        if isSelected {
            context.drawLayer { layer in
                layer.addFilter(.shadow(color: Palette.neonRed.opacity(0.85), radius: 5))
                layer.fill(path, with: .color(Palette.neonRed))
            }
        } else {
            context.fill(path, with: .color(Palette.pinStub))
        }
    }

    private func drawPinNumber(
        pin: PinPlacement,
        isSelected: Bool,
        fontSize: CGFloat,
        transform: CanvasTransform,
        in context: inout GraphicsContext
    ) {
        let pt = transform.point(pin.numberAnchor)
        let text = Text(pin.pinNumber)
            .font(.system(size: fontSize, weight: isSelected ? .bold : .regular, design: .monospaced))
            .foregroundColor(isSelected ? Color.white : Palette.pinNumber)
        context.draw(context.resolve(text), at: pt, anchor: .center)
    }

    private func drawPinLabel(
        pin: PinPlacement,
        isSelected: Bool,
        fontSize: CGFloat,
        isDetail: Bool,
        transform: CanvasTransform,
        in context: inout GraphicsContext
    ) {
        let pt = transform.point(pin.labelAnchor)
        let labelColor = isSelected ? Color(red: 1.0, green: 0.48, blue: 0.54) : Palette.neonRed
        let text = Text(pin.pinName)
            .font(.system(size: fontSize, weight: isSelected ? .bold : .semibold, design: .monospaced))
            .foregroundColor(labelColor)
        let resolved = context.resolve(text)
        let anchor: UnitPoint
        switch pin.labelAlignment {
        case .leading:
            anchor = .leading
        case .trailing:
            anchor = .trailing
        case .center:
            anchor = .center
        }

        if isDetail {
            context.drawLayer { layer in
                layer.addFilter(
                    .shadow(
                        color: Palette.neonRed.opacity(isSelected ? 0.95 : 0.55),
                        radius: isSelected ? 7.5 : 3.2
                    )
                )
                if pin.labelRotationDegrees != 0 {
                    layer.translateBy(x: pt.x, y: pt.y)
                    layer.rotate(by: .degrees(pin.labelRotationDegrees))
                    layer.draw(resolved, at: .zero, anchor: anchor)
                } else {
                    layer.draw(resolved, at: pt, anchor: anchor)
                }
            }
        } else if pin.labelRotationDegrees != 0 {
            context.drawLayer { layer in
                layer.translateBy(x: pt.x, y: pt.y)
                layer.rotate(by: .degrees(pin.labelRotationDegrees))
                layer.draw(resolved, at: .zero, anchor: anchor)
            }
        } else {
            context.draw(resolved, at: pt, anchor: anchor)
        }
    }

    private func drawGridBall(
        pin: PinPlacement,
        ballRect: CGRect,
        isSelected: Bool,
        isDetail: Bool,
        showCompactLabel: Bool,
        in context: inout GraphicsContext
    ) {
        let path = Path(ellipseIn: ballRect)
        context.fill(path, with: .color(isSelected ? Palette.neonRedSoft : Color.white.opacity(0.06)))
        if isSelected {
            context.drawLayer { layer in
                layer.addFilter(.shadow(color: Palette.neonRed.opacity(0.9), radius: 6))
                layer.stroke(path, with: .color(Palette.neonRed), lineWidth: 2.0)
            }
        } else {
            context.stroke(path, with: .color(Palette.bodyOutline.opacity(0.9)), lineWidth: isDetail ? 1.5 : 1.0)
        }

        if isDetail {
            let coordSize = max(7.5, min(11.0, ballRect.width * 0.22))
            let coordText = Text(pin.pinNumber)
                .font(.system(size: coordSize, weight: .regular, design: .monospaced))
                .foregroundColor(isSelected ? Color.white : Palette.pinNumber)
            context.draw(
                context.resolve(coordText),
                at: CGPoint(x: ballRect.midX, y: ballRect.midY - ballRect.height * 0.18),
                anchor: .center
            )

            let nameSize = max(8.5, min(15.0, ballRect.width * 0.28))
            let nameText = Text(pin.pinName)
                .font(.system(size: nameSize, weight: isSelected ? .bold : .semibold, design: .monospaced))
                .foregroundColor(isSelected ? Color(red: 1.0, green: 0.48, blue: 0.54) : Palette.neonRed)
            let resolved = context.resolve(nameText)
            context.drawLayer { layer in
                layer.addFilter(.shadow(color: Palette.neonRed.opacity(isSelected ? 0.95 : 0.55), radius: isSelected ? 7 : 3))
                layer.draw(
                    resolved,
                    at: CGPoint(x: ballRect.midX, y: ballRect.midY + ballRect.height * 0.14),
                    anchor: .center
                )
            }
        } else if showCompactLabel {
            let nameSize = max(5.5, min(10.0, ballRect.width * 0.30))
            let nameText = Text(pin.pinName)
                .font(.system(size: nameSize, weight: .semibold, design: .monospaced))
                .foregroundColor(Palette.neonRed)
            context.draw(
                context.resolve(nameText),
                at: CGPoint(x: ballRect.midX, y: ballRect.midY),
                anchor: .center
            )
        }
    }

    private func computeNumberFontSize(pitchPx: CGFloat) -> CGFloat {
        switch geometry.family {
        case .quad:
            return max(6.2, min(10.5, pitchPx * 0.54))
        case .single:
            return max(9.5, min(13.0, pitchPx * 0.28))
        default:
            return max(7.5, min(12.0, pitchPx * 0.42))
        }
    }

    private func computeLabelFontSize(pitchPx: CGFloat) -> CGFloat {
        switch geometry.family {
        case .quad:
            return max(6.8, min(11.5, pitchPx * 0.62))
        case .single:
            return max(11.0, min(15.0, pitchPx * 0.34))
        default:
            return max(8.5, min(15.0, pitchPx * 0.50))
        }
    }

    private func computeCompactLabelFontSize(pitchPx: CGFloat) -> CGFloat {
        switch geometry.family {
        case .quad:
            return max(4.8, min(8.5, pitchPx * 0.68))
        case .single:
            return max(7.5, min(10.5, pitchPx * 0.66))
        case .sot:
            return max(7.0, min(11.0, pitchPx * 0.48))
        case .dual:
            return max(5.5, min(10.5, pitchPx * 0.62))
        case .grid:
            return max(5.5, min(10.0, pitchPx * 0.30))
        }
    }
}

struct PinoutSkeletonView: View {
    var body: some View {
        Canvas { context, size in
            let bodyHeight = min(size.height * 0.62, 110)
            let bodyWidth = min(size.width * 0.30, max(54, bodyHeight * 0.82))
            let bodyRect = CGRect(
                x: (size.width - bodyWidth) * 0.5,
                y: (size.height - bodyHeight) * 0.5,
                width: bodyWidth,
                height: bodyHeight
            )
            let bodyPath = Path(roundedRect: bodyRect, cornerRadius: 5)
            context.fill(bodyPath, with: .color(Color.white.opacity(0.03)))
            context.stroke(bodyPath, with: .color(Color.white.opacity(0.16)), lineWidth: 1.2)

            let stubLength: CGFloat = min(14, max(8, bodyWidth * 0.18))
            let stubHeight: CGFloat = 4
            let rows = 4
            for i in 0..<rows {
                let frac = (CGFloat(i) + 0.5) / CGFloat(rows)
                let cy = bodyRect.minY + bodyRect.height * frac
                let leftStub = CGRect(x: bodyRect.minX - stubLength, y: cy - stubHeight * 0.5, width: stubLength, height: stubHeight)
                let rightStub = CGRect(x: bodyRect.maxX, y: cy - stubHeight * 0.5, width: stubLength, height: stubHeight)
                context.fill(Path(roundedRect: leftStub, cornerRadius: 1), with: .color(Color.white.opacity(0.12)))
                context.fill(Path(roundedRect: rightStub, cornerRadius: 1), with: .color(Color.white.opacity(0.12)))
            }
        }
        .accessibilityHidden(true)
    }
}

private struct CanvasTransform {
    let scale: CGFloat
    let offsetX: CGFloat
    let offsetY: CGFloat
    let originX: CGFloat
    let originY: CGFloat

    init(size: CGSize, bounds: PinRect, padding: CGFloat) {
        let availW = max(1, size.width - padding * 2)
        let availH = max(1, size.height - padding * 2)
        let bw = max(CGFloat(bounds.width), 0.001)
        let bh = max(CGFloat(bounds.height), 0.001)
        let s = min(availW / bw, availH / bh)
        self.scale = s
        self.originX = CGFloat(bounds.x)
        self.originY = CGFloat(bounds.y)
        self.offsetX = (size.width - bw * s) * 0.5
        self.offsetY = (size.height - bh * s) * 0.5
    }

    func point(_ p: PinPoint) -> CGPoint {
        CGPoint(
            x: (CGFloat(p.x) - originX) * scale + offsetX,
            y: (CGFloat(p.y) - originY) * scale + offsetY
        )
    }

    func rect(_ r: PinRect) -> CGRect {
        CGRect(
            x: (CGFloat(r.x) - originX) * scale + offsetX,
            y: (CGFloat(r.y) - originY) * scale + offsetY,
            width: CGFloat(r.width) * scale,
            height: CGFloat(r.height) * scale
        )
    }

    func inversePoint(_ p: CGPoint) -> PinPoint {
        PinPoint(
            x: Double((p.x - offsetX) / scale + originX),
            y: Double((p.y - offsetY) / scale + originY)
        )
    }
}
