import SwiftUI
import PinOneKit

extension PinoutCanvas {
    func drawPinout(in context: inout GraphicsContext, transform: PinoutTransform, canvasSize: CGSize) {
        let isDetail = style == .detail
        let isCompactOutlineOnly = !isDetail && geometry.pins.count > 32
        let showCompactLabels = !isDetail && !isCompactOutlineOnly
        let isFilterActive = isDetail && highlightedPinNumbers != nil
        let bodyRect = transform.rect(geometry.bodyRect)
        let basePitchPx = CGFloat(geometry.pinPitch) * transform.baseScale
        let zoom = transform.zoomScale
        let strokeWidth: CGFloat = (isDetail ? 1.8 : 1.25) * min(zoom, 2.2)

        if let pad = geometry.exposedPad, pad.style == .topTab {
            let padDimmed = isFilterActive && !highlightExposedPad
            let padEmphasized = isDetail && (selectedPinName == pad.pinName || (isFilterActive && highlightExposedPad))
            drawWithOpacity(in: &context, dimmed: padDimmed) { ctx in
                drawTopTab(pad, in: &ctx, transform: transform, strokeWidth: strokeWidth, basePitchPx: basePitchPx, isEmphasized: padEmphasized)
            }
        }

        let bodyCorner = min(bodyRect.width, bodyRect.height) * (geometry.family == .quad ? 0.03 : 0.045)
        let bodyPath = Path(roundedRect: bodyRect, cornerRadius: max(2, min(bodyCorner, (isDetail ? 8 : 4) * zoom)))
        context.fill(bodyPath, with: .color(Color(red: 0.03, green: 0.03, blue: 0.04)))
        context.stroke(bodyPath, with: .color(Palette.bodyOutline), lineWidth: strokeWidth)

        if let pad = geometry.exposedPad, pad.style == .internalDashed {
            let padDimmed = isFilterActive && !highlightExposedPad
            let padEmphasized = isDetail && (selectedPinName == pad.pinName || (isFilterActive && highlightExposedPad))
            drawWithOpacity(in: &context, dimmed: padDimmed) { ctx in
                drawInternalPad(pad, in: &ctx, transform: transform, isDetail: isDetail, basePitchPx: basePitchPx, isEmphasized: padEmphasized)
            }
        }

        drawPin1Dot(in: &context, transform: transform)

        if isDetail && geometry.family != .grid {
            drawMarking(in: &context, transform: transform, bodyRect: bodyRect)
        }

        if isCompactOutlineOnly {
            drawCompactPinCount(in: &context, bodyRect: bodyRect)
        }

        if isDetail && !geometry.gridAxisLabels.isEmpty {
            drawGridAxisLabels(in: &context, transform: transform, basePitchPx: basePitchPx)
        }

        let numberFontSize = computeNumberFontSize(pitchPx: basePitchPx) * zoom
        let labelFontSize = (isDetail ? computeLabelFontSize(pitchPx: basePitchPx) : computeCompactLabelFontSize(pitchPx: basePitchPx)) * zoom

        for pin in geometry.pins {
            let isMatched = isFilterActive && (highlightedPinNumbers?.contains(pin.pinNumber) ?? false)
            let isDimmed = isFilterActive && !isMatched
            let isEmphasized = isDetail && (selectedPinName == pin.pinName || isMatched)
            let stubRect = transform.rect(pin.stubRect)

            drawWithOpacity(in: &context, dimmed: isDimmed) { ctx in
                if pin.isBall {
                    drawGridBall(
                        pin: pin,
                        ballRect: stubRect,
                        isEmphasized: isEmphasized,
                        isDimmed: isDimmed,
                        isDetail: isDetail,
                        showCompactLabel: showCompactLabels,
                        zoom: zoom,
                        in: &ctx
                    )
                } else {
                    drawPinStub(stubRect: stubRect, isEmphasized: isEmphasized, isDimmed: isDimmed, in: &ctx)
                    if isDetail {
                        drawPinNumber(pin: pin, isEmphasized: isEmphasized, fontSize: numberFontSize, transform: transform, in: &ctx)
                    }
                    if isDetail || showCompactLabels {
                        drawPinLabel(
                            pin: pin,
                            isEmphasized: isEmphasized,
                            isDimmed: isDimmed,
                            fontSize: labelFontSize,
                            isDetail: isDetail,
                            transform: transform,
                            in: &ctx
                        )
                    }
                }
            }
        }

        if isDetail && transform.zoomScale < 1.05 {
            drawTopViewCaption(in: &context, canvasSize: canvasSize)
        }
    }

    private func drawTopViewCaption(in context: inout GraphicsContext, canvasSize: CGSize) {
        let text = Text("TOP VIEW")
            .font(.system(size: 9.5, weight: .semibold, design: .monospaced))
            .tracking(1.0)
            .foregroundColor(Color.white.opacity(0.48))
        context.draw(context.resolve(text), at: CGPoint(x: 10, y: 8), anchor: .topLeading)
    }

    private func drawWithOpacity(in context: inout GraphicsContext, dimmed: Bool, draw: (inout GraphicsContext) -> Void) {
        if dimmed {
            context.drawLayer { layer in
                layer.opacity = 0.20
                draw(&layer)
            }
        } else {
            draw(&context)
        }
    }

    private func drawTopTab(
        _ pad: ExposedPadPlacement,
        in context: inout GraphicsContext,
        transform: PinoutTransform,
        strokeWidth: CGFloat,
        basePitchPx: CGFloat,
        isEmphasized: Bool
    ) {
        let tabRect = transform.rect(pad.rect)
        let corner = min(tabRect.width, tabRect.height) * 0.14
        let tabPath = Path(roundedRect: tabRect, cornerRadius: max(2, corner))

        context.fill(tabPath, with: .color(isEmphasized ? Palette.neonRedSoft : Color.white.opacity(0.05)))
        context.stroke(
            tabPath,
            with: .color(isEmphasized ? Palette.neonRed : Palette.bodyOutline.opacity(0.85)),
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
            let fontSize = computeLabelFontSize(pitchPx: basePitchPx) * transform.zoomScale
            let text = Text("TAB: \(pad.pinName)")
                .font(.system(size: fontSize, weight: isEmphasized ? .bold : .semibold, design: .monospaced))
                .foregroundColor(isEmphasized ? Color(red: 1.0, green: 0.45, blue: 0.52) : Palette.neonRed)
            let resolved = context.resolve(text)
            context.drawLayer { layer in
                layer.addFilter(.shadow(color: Palette.neonRed.opacity(isEmphasized ? 0.95 : 0.55), radius: isEmphasized ? 7 : 3.5))
                layer.draw(resolved, at: labelPoint, anchor: .center)
            }
        }
    }

    private func drawInternalPad(
        _ pad: ExposedPadPlacement,
        in context: inout GraphicsContext,
        transform: PinoutTransform,
        isDetail: Bool,
        basePitchPx: CGFloat,
        isEmphasized: Bool
    ) {
        let padRect = transform.rect(pad.rect)
        let padPath = Path(roundedRect: padRect, cornerRadius: 2 * transform.zoomScale)
        context.fill(padPath, with: .color(isEmphasized ? Palette.neonRedSoft : Color.white.opacity(0.04)))
        let dashScale = min(transform.zoomScale, 2.2)
        context.stroke(
            padPath,
            with: .color(isEmphasized ? Palette.neonRed : Color.white.opacity(0.45)),
            style: StrokeStyle(lineWidth: (isDetail ? 1.2 : 0.8) * dashScale, dash: isDetail ? [4 * dashScale, 3 * dashScale] : [2, 2])
        )
        if isDetail {
            let labelPt = transform.point(pad.labelAnchor)
            let fontSize = max(7.5, min(11.0, basePitchPx * 0.34)) * transform.zoomScale
            let text = Text("EP: \(pad.pinName)")
                .font(.system(size: fontSize, weight: .medium, design: .monospaced))
                .foregroundColor(isEmphasized ? Palette.neonRed : Palette.pinNumber)
            context.draw(context.resolve(text), at: labelPt, anchor: .center)
        }
    }

    private func drawPin1Dot(in context: inout GraphicsContext, transform: PinoutTransform) {
        guard geometry.family != .single, geometry.hasPin1Dot else { return }
        let center = transform.point(geometry.pin1DotCenter)
        let radius = max((style == .detail ? 2.6 : 1.4) * transform.zoomScale, CGFloat(geometry.pin1DotRadius) * transform.scale)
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

    private func drawMarking(in context: inout GraphicsContext, transform: PinoutTransform, bodyRect: CGRect) {
        let markingText = variant.marking?.first ?? partName
        let maxChars = max(markingText.count, 3)
        let baseBodyW = bodyRect.width / transform.zoomScale
        let baseBodyH = bodyRect.height / transform.zoomScale
        let widthBasedSize = (baseBodyW * 0.62) / (CGFloat(maxChars) * 0.64)
        let heightBasedSize = baseBodyH * 0.14
        let fontSize = max(8.5, min(17.0, min(widthBasedSize, heightBasedSize))) * transform.zoomScale
        let text = Text(markingText)
            .font(.system(size: fontSize, weight: .semibold, design: .monospaced))
            .foregroundColor(Palette.marking)
        let center = transform.point(geometry.markingCenter)
        context.draw(context.resolve(text), at: center, anchor: .center)
    }

    private func drawGridAxisLabels(in context: inout GraphicsContext, transform: PinoutTransform, basePitchPx: CGFloat) {
        let fontSize = max(9.0, min(14.0, basePitchPx * 0.24)) * transform.zoomScale
        for item in geometry.gridAxisLabels {
            let pt = transform.point(item.position)
            let text = Text(item.text)
                .font(.system(size: fontSize, weight: .semibold, design: .monospaced))
                .foregroundColor(Palette.pinNumber)
            context.draw(context.resolve(text), at: pt, anchor: .center)
        }
    }

    private func drawPinStub(stubRect: CGRect, isEmphasized: Bool, isDimmed: Bool, in context: inout GraphicsContext) {
        let corner = min(stubRect.width, stubRect.height) * 0.18
        let path = Path(roundedRect: stubRect, cornerRadius: max(0.8, min(corner, 2.0)))
        if isEmphasized && !isDimmed {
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
        isEmphasized: Bool,
        fontSize: CGFloat,
        transform: PinoutTransform,
        in context: inout GraphicsContext
    ) {
        let pt = transform.point(pin.numberAnchor)
        let text = Text(pin.pinNumber)
            .font(.system(size: fontSize, weight: isEmphasized ? .bold : .regular, design: .monospaced))
            .foregroundColor(isEmphasized ? Color.white : Palette.pinNumber)
        context.draw(context.resolve(text), at: pt, anchor: .center)
    }

    private func drawPinLabel(
        pin: PinPlacement,
        isEmphasized: Bool,
        isDimmed: Bool,
        fontSize: CGFloat,
        isDetail: Bool,
        transform: PinoutTransform,
        in context: inout GraphicsContext
    ) {
        let pt = transform.point(pin.labelAnchor)
        let labelColor = isEmphasized ? Color(red: 1.0, green: 0.48, blue: 0.54) : Palette.neonRed
        let text = Text(pin.pinName)
            .font(.system(size: fontSize, weight: isEmphasized ? .bold : .semibold, design: .monospaced))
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

        if isDetail && !isDimmed {
            context.drawLayer { layer in
                layer.addFilter(
                    .shadow(
                        color: Palette.neonRed.opacity(isEmphasized ? 0.95 : 0.55),
                        radius: isEmphasized ? 7.5 : 3.2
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
        isEmphasized: Bool,
        isDimmed: Bool,
        isDetail: Bool,
        showCompactLabel: Bool,
        zoom: CGFloat,
        in context: inout GraphicsContext
    ) {
        let path = Path(ellipseIn: ballRect)
        context.fill(path, with: .color(isEmphasized ? Palette.neonRedSoft : Color.white.opacity(0.06)))
        let lineScale = min(zoom, 2.2)
        if isEmphasized && !isDimmed {
            context.drawLayer { layer in
                layer.addFilter(.shadow(color: Palette.neonRed.opacity(0.9), radius: 6))
                layer.stroke(path, with: .color(Palette.neonRed), lineWidth: 2.0 * lineScale)
            }
        } else {
            context.stroke(path, with: .color(Palette.bodyOutline.opacity(0.9)), lineWidth: (isDetail ? 1.5 : 1.0) * lineScale)
        }

        let baseBallWidth = ballRect.width / zoom
        if isDetail {
            let coordSize = max(7.5, min(11.0, baseBallWidth * 0.22)) * zoom
            let coordText = Text(pin.pinNumber)
                .font(.system(size: coordSize, weight: .regular, design: .monospaced))
                .foregroundColor(isEmphasized ? Color.white : Palette.pinNumber)
            context.draw(
                context.resolve(coordText),
                at: CGPoint(x: ballRect.midX, y: ballRect.midY - ballRect.height * 0.18),
                anchor: .center
            )

            let nameSize = max(8.5, min(15.0, baseBallWidth * 0.28)) * zoom
            let nameText = Text(pin.pinName)
                .font(.system(size: nameSize, weight: isEmphasized ? .bold : .semibold, design: .monospaced))
                .foregroundColor(isEmphasized ? Color(red: 1.0, green: 0.48, blue: 0.54) : Palette.neonRed)
            let resolved = context.resolve(nameText)
            if isDimmed {
                context.draw(resolved, at: CGPoint(x: ballRect.midX, y: ballRect.midY + ballRect.height * 0.14), anchor: .center)
            } else {
                context.drawLayer { layer in
                    layer.addFilter(.shadow(color: Palette.neonRed.opacity(isEmphasized ? 0.95 : 0.55), radius: isEmphasized ? 7 : 3))
                    layer.draw(resolved, at: CGPoint(x: ballRect.midX, y: ballRect.midY + ballRect.height * 0.14), anchor: .center)
                }
            }
        } else if showCompactLabel {
            let nameSize = max(5.5, min(10.0, baseBallWidth * 0.30)) * zoom
            let nameText = Text(pin.pinName)
                .font(.system(size: nameSize, weight: .semibold, design: .monospaced))
                .foregroundColor(Palette.neonRed)
            context.draw(context.resolve(nameText), at: CGPoint(x: ballRect.midX, y: ballRect.midY), anchor: .center)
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
