import SwiftUI
import PinOneKit

struct PinoutTransform: Sendable {
    let baseScale: CGFloat
    let zoomScale: CGFloat
    let scale: CGFloat
    let offsetX: CGFloat
    let offsetY: CGFloat
    let originX: CGFloat
    let originY: CGFloat

    init(
        size: CGSize,
        bounds: PinRect,
        padding: CGFloat,
        zoomScale: CGFloat = 1.0,
        panOffset: CGSize = .zero,
        clampsPan: Bool = true
    ) {
        let availW = max(1, size.width - padding * 2)
        let availH = max(1, size.height - padding * 2)
        let bw = max(CGFloat(bounds.width), 0.001)
        let bh = max(CGFloat(bounds.height), 0.001)
        let base = min(availW / bw, availH / bh)
        let effectiveZoom = max(1.0, zoomScale)
        let effectiveScale = base * effectiveZoom
        let contentW = bw * effectiveScale
        let contentH = bh * effectiveScale
        let clamped = !clampsPan ? panOffset : Self.clampOffset(
            panOffset,
            contentWidth: contentW,
            contentHeight: contentH,
            availableWidth: availW,
            availableHeight: availH
        )
        self.baseScale = base
        self.zoomScale = effectiveZoom
        self.scale = effectiveScale
        self.originX = CGFloat(bounds.x)
        self.originY = CGFloat(bounds.y)
        self.offsetX = (size.width - contentW) * 0.5 + clamped.width
        self.offsetY = (size.height - contentH) * 0.5 + clamped.height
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

    static func clampOffset(
        _ offset: CGSize,
        size: CGSize,
        bounds: PinRect,
        padding: CGFloat,
        zoomScale: CGFloat
    ) -> CGSize {
        let availW = max(1, size.width - padding * 2)
        let availH = max(1, size.height - padding * 2)
        let bw = max(CGFloat(bounds.width), 0.001)
        let bh = max(CGFloat(bounds.height), 0.001)
        let base = min(availW / bw, availH / bh)
        let effectiveScale = base * max(1.0, zoomScale)
        return clampOffset(
            offset,
            contentWidth: bw * effectiveScale,
            contentHeight: bh * effectiveScale,
            availableWidth: availW,
            availableHeight: availH
        )
    }

    static func clampOffset(
        _ offset: CGSize,
        contentWidth: CGFloat,
        contentHeight: CGFloat,
        availableWidth: CGFloat,
        availableHeight: CGFloat
    ) -> CGSize {
        let maxX = max(0, (contentWidth - availableWidth) * 0.5)
        let maxY = max(0, (contentHeight - availableHeight) * 0.5)
        return CGSize(
            width: min(maxX, max(-maxX, offset.width)),
            height: min(maxY, max(-maxY, offset.height))
        )
    }

    static func panOffsetToCenter(
        layoutPoint: PinPoint,
        in size: CGSize,
        bounds: PinRect,
        padding: CGFloat,
        zoomScale: CGFloat
    ) -> CGSize {
        let base = PinoutTransform(size: size, bounds: bounds, padding: padding, zoomScale: zoomScale, panOffset: .zero)
        let drawnPoint = base.point(layoutPoint)
        let rawOffset = CGSize(
            width: size.width * 0.5 - drawnPoint.x,
            height: size.height * 0.5 - drawnPoint.y
        )
        return clampOffset(rawOffset, size: size, bounds: bounds, padding: padding, zoomScale: zoomScale)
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
