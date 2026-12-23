import UIKit
import PinOneKit

@MainActor
enum PinoutPDFVectorDrawing {
    static func drawPinoutBox(in cg: CGContext, rect: CGRect, part: PartRecord, variant: PartVariant) {
        cg.saveGState()
        cg.setFillColor(UIColor.white.cgColor)
        cg.fill(rect)
        cg.setStrokeColor(UIColor(white: 0.75, alpha: 1.0).cgColor)
        cg.setLineWidth(0.75)
        cg.stroke(rect)

        let topViewAttrs: [NSAttributedString.Key: Any] = [
            .font: UIFont.monospacedSystemFont(ofSize: 8, weight: .bold),
            .foregroundColor: UIColor.black
        ]
        ("TOP VIEW" as NSString).draw(at: CGPoint(x: rect.minX + 8, y: rect.minY + 6), withAttributes: topViewAttrs)

        let geometry = PinLayout.layout(for: variant)
        let innerRect = CGRect(x: rect.minX + 6, y: rect.minY + 16, width: rect.width - 12, height: rect.height - 22)
        let transform = PinoutTransform(size: innerRect.size, bounds: geometry.bounds, padding: 10)

        cg.translateBy(x: innerRect.minX, y: innerRect.minY)
        drawVectorPinout(in: cg, geometry: geometry, transform: transform, partName: part.name, variant: variant)
        cg.restoreGState()
    }

    private static func drawVectorPinout(
        in cg: CGContext,
        geometry: PinoutGeometry,
        transform: PinoutTransform,
        partName: String,
        variant: PartVariant
    ) {
        let bodyRect = transform.rect(geometry.bodyRect)
        let pitchPx = CGFloat(geometry.pinPitch) * transform.baseScale

        if let pad = geometry.exposedPad, pad.style == .topTab {
            drawTopTab(in: cg, pad: pad, transform: transform, pitchPx: pitchPx, variant: variant)
        }

        let bodyCorner = max(2, min(min(bodyRect.width, bodyRect.height) * 0.04, 6))
        let bodyPath = UIBezierPath(roundedRect: bodyRect, cornerRadius: bodyCorner)
        cg.setFillColor(UIColor(white: 0.97, alpha: 1.0).cgColor)
        cg.addPath(bodyPath.cgPath)
        cg.fillPath()
        cg.setStrokeColor(UIColor.black.cgColor)
        cg.setLineWidth(1.3)
        cg.addPath(bodyPath.cgPath)
        cg.strokePath()

        if let pad = geometry.exposedPad, pad.style == .internalDashed {
            let padRect = transform.rect(pad.rect)
            cg.saveGState()
            cg.setFillColor(UIColor(white: 0.93, alpha: 1.0).cgColor)
            cg.fill(padRect)
            cg.setStrokeColor(UIColor(white: 0.3, alpha: 1.0).cgColor)
            cg.setLineWidth(0.9)
            cg.setLineDash(phase: 0, lengths: [3, 2])
            cg.stroke(padRect)
            cg.restoreGState()
            drawCenteredText(
                "EP: \(pad.pinName)",
                at: transform.point(pad.labelAnchor),
                font: UIFont.monospacedSystemFont(ofSize: max(6.5, min(9.5, pitchPx * 0.3)), weight: .medium),
                color: UIColor(white: 0.2, alpha: 1.0)
            )
        }

        if geometry.family != .single && geometry.hasPin1Dot {
            let center = transform.point(geometry.pin1DotCenter)
            let radius = max(2.2, CGFloat(geometry.pin1DotRadius) * transform.scale)
            cg.setFillColor(UIColor.black.cgColor)
            cg.fillEllipse(in: CGRect(x: center.x - radius, y: center.y - radius, width: radius * 2, height: radius * 2))
        }

        if geometry.family != .grid {
            let marking = variant.marking?.first ?? partName
            let wSize = (bodyRect.width * 0.62) / (CGFloat(max(marking.count, 3)) * 0.64)
            let hSize = bodyRect.height * 0.14
            let mFont = UIFont.monospacedSystemFont(ofSize: max(7, min(13, min(wSize, hSize))), weight: .semibold)
            drawCenteredText(marking, at: transform.point(geometry.markingCenter), font: mFont, color: UIColor(white: 0.45, alpha: 1.0))
        }

        let axisFont = UIFont.monospacedSystemFont(ofSize: max(7, min(10.5, pitchPx * 0.24)), weight: .semibold)
        for axis in geometry.gridAxisLabels {
            drawCenteredText(axis.text, at: transform.point(axis.position), font: axisFont, color: UIColor(white: 0.3, alpha: 1.0))
        }

        let numSize = max(5.5, min(9.5, pitchPx * (geometry.family == .quad ? 0.5 : 0.38)))
        let lblSize = max(6.2, min(11.5, pitchPx * (geometry.family == .quad ? 0.56 : 0.46)))
        let numFont = UIFont.monospacedSystemFont(ofSize: numSize, weight: .regular)
        let lblFont = UIFont.monospacedSystemFont(ofSize: lblSize, weight: .bold)

        for pin in geometry.pins {
            let stubRect = transform.rect(pin.stubRect)
            if pin.isBall {
                cg.setFillColor(UIColor(white: 0.96, alpha: 1.0).cgColor)
                cg.fillEllipse(in: stubRect)
                cg.setStrokeColor(UIColor.black.cgColor)
                cg.setLineWidth(1.1)
                cg.strokeEllipse(in: stubRect)
                let cFont = UIFont.monospacedSystemFont(ofSize: max(6, min(8.5, stubRect.width * 0.22)), weight: .regular)
                let nFont = UIFont.monospacedSystemFont(ofSize: max(6.5, min(10.5, stubRect.width * 0.27)), weight: .bold)
                drawCenteredText(pin.pinNumber, at: CGPoint(x: stubRect.midX, y: stubRect.midY - stubRect.height * 0.18), font: cFont, color: UIColor(white: 0.3, alpha: 1.0))
                drawCenteredText(pin.pinName, at: CGPoint(x: stubRect.midX, y: stubRect.midY + stubRect.height * 0.14), font: nFont, color: .black)
            } else {
                cg.setFillColor(UIColor.black.cgColor)
                cg.fill(stubRect)
                drawCenteredText(pin.pinNumber, at: transform.point(pin.numberAnchor), font: numFont, color: UIColor(white: 0.3, alpha: 1.0))
                drawAlignedLabel(in: cg, pin: pin, transform: transform, font: lblFont)
            }
        }
    }

    private static func drawTopTab(
        in cg: CGContext,
        pad: ExposedPadPlacement,
        transform: PinoutTransform,
        pitchPx: CGFloat,
        variant: PartVariant
    ) {
        let tabRect = transform.rect(pad.rect)
        let path = UIBezierPath(roundedRect: tabRect, cornerRadius: max(2, min(tabRect.width, tabRect.height) * 0.14))
        cg.setFillColor(UIColor(white: 0.94, alpha: 1.0).cgColor)
        cg.addPath(path.cgPath)
        cg.fillPath()
        cg.setStrokeColor(UIColor.black.cgColor)
        cg.setLineWidth(1.2)
        cg.addPath(path.cgPath)
        cg.strokePath()

        if variant.package.name.uppercased().contains("TO-220") {
            let r = min(tabRect.width, tabRect.height) * 0.24
            let hole = CGRect(x: tabRect.midX - r, y: tabRect.midY - r, width: r * 2, height: r * 2)
            cg.setFillColor(UIColor.white.cgColor)
            cg.fillEllipse(in: hole)
            cg.setStrokeColor(UIColor.black.cgColor)
            cg.setLineWidth(1.0)
            cg.strokeEllipse(in: hole)
        }

        drawCenteredText(
            "TAB: \(pad.pinName)",
            at: transform.point(pad.labelAnchor),
            font: UIFont.monospacedSystemFont(ofSize: max(7, min(11, pitchPx * 0.34)), weight: .bold),
            color: .black
        )
    }

    private static func drawCenteredText(_ text: String, at point: CGPoint, font: UIFont, color: UIColor) {
        let attrs: [NSAttributedString.Key: Any] = [.font: font, .foregroundColor: color]
        let size = (text as NSString).size(withAttributes: attrs)
        (text as NSString).draw(at: CGPoint(x: point.x - size.width * 0.5, y: point.y - size.height * 0.5), withAttributes: attrs)
    }

    private static func drawAlignedLabel(in cg: CGContext, pin: PinPlacement, transform: PinoutTransform, font: UIFont) {
        let attrs: [NSAttributedString.Key: Any] = [.font: font, .foregroundColor: UIColor.black]
        let size = (pin.pinName as NSString).size(withAttributes: attrs)
        let pt = transform.point(pin.labelAnchor)

        let drawX: CGFloat
        switch pin.labelAlignment {
        case .leading:
            drawX = 0
        case .trailing:
            drawX = -size.width
        case .center:
            drawX = -size.width * 0.5
        }
        let drawY = -size.height * 0.5

        cg.saveGState()
        cg.translateBy(x: pt.x, y: pt.y)
        if pin.labelRotationDegrees != 0 {
            cg.rotate(by: CGFloat(pin.labelRotationDegrees) * .pi / 180.0)
        }
        (pin.pinName as NSString).draw(at: CGPoint(x: drawX, y: drawY), withAttributes: attrs)
        cg.restoreGState()
    }
}
