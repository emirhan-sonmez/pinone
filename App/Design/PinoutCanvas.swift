import SwiftUI
import UIKit
import PinOneKit

enum PinoutCanvasStyle: Sendable {
    case compact
    case detail
}

struct PinoutCanvas: View, Animatable {
    let variant: PartVariant
    let partName: String
    let pinDefinitions: [String: PinInfo]
    let style: PinoutCanvasStyle
    let selectedPinName: String?
    let highlightedPinNumbers: Set<String>?
    let highlightExposedPad: Bool
    var zoomScale: CGFloat
    var panOffset: CGSize
    let onSelectPin: ((String) -> Void)?
    let onDoubleTap: ((CGPoint) -> Void)?

    let geometry: PinoutGeometry

    init(
        variant: PartVariant,
        partName: String,
        pinDefinitions: [String: PinInfo],
        style: PinoutCanvasStyle,
        selectedPinName: String? = nil,
        highlightedPinNumbers: Set<String>? = nil,
        highlightExposedPad: Bool = false,
        zoomScale: CGFloat = 1.0,
        panOffset: CGSize = .zero,
        onSelectPin: ((String) -> Void)? = nil,
        onDoubleTap: ((CGPoint) -> Void)? = nil
    ) {
        self.variant = variant
        self.partName = partName
        self.pinDefinitions = pinDefinitions
        self.style = style
        self.selectedPinName = selectedPinName
        self.highlightedPinNumbers = highlightedPinNumbers
        self.highlightExposedPad = highlightExposedPad
        self.zoomScale = zoomScale
        self.panOffset = panOffset
        self.onSelectPin = onSelectPin
        self.onDoubleTap = onDoubleTap
        self.geometry = PinLayout.layout(for: variant)
    }

    nonisolated var animatableData: AnimatablePair<CGFloat, AnimatablePair<CGFloat, CGFloat>> {
        get {
            AnimatablePair(zoomScale, AnimatablePair(panOffset.width, panOffset.height))
        }
        set {
            zoomScale = newValue.first
            panOffset = CGSize(width: newValue.second.first, height: newValue.second.second)
        }
    }

    private var padding: CGFloat {
        style == .detail ? 10 : 6
    }

    var body: some View {
        if style == .detail, let onSelectPin {
            GeometryReader { proxy in
                let transform = PinoutTransform(
                    size: proxy.size,
                    bounds: geometry.bounds,
                    padding: padding,
                    zoomScale: zoomScale,
                    panOffset: panOffset,
                    clampsPan: false
                )
                ZStack {
                    Canvas { context, size in
                        drawPinout(in: &context, transform: transform, canvasSize: size)
                    }
                    .accessibilityHidden(true)

                    accessibilityPinTargets(transform: transform, onSelectPin: onSelectPin)
                    tapOverlay(transform: transform, onSelectPin: onSelectPin)
                }
            }
        } else {
            Canvas { context, size in
                let transform = PinoutTransform(
                    size: size,
                    bounds: geometry.bounds,
                    padding: padding,
                    zoomScale: zoomScale,
                    panOffset: panOffset,
                    clampsPan: false
                )
                drawPinout(in: &context, transform: transform, canvasSize: size)
            }
            .accessibilityHidden(true)
        }
    }

    @ViewBuilder
    private func tapOverlay(transform: PinoutTransform, onSelectPin: @escaping (String) -> Void) -> some View {
        if let onDoubleTap {
            Color.clear
                .contentShape(Rectangle())
                .gesture(
                    SpatialTapGesture(count: 2)
                        .onEnded { value in
                            onDoubleTap(value.location)
                        }
                )
                .simultaneousGesture(
                    SpatialTapGesture(count: 1)
                        .onEnded { value in
                            handleTap(at: value.location, transform: transform, onSelectPin: onSelectPin)
                        }
                )
                .accessibilityHidden(true)
        } else {
            Color.clear
                .contentShape(Rectangle())
                .gesture(
                    SpatialTapGesture()
                        .onEnded { value in
                            handleTap(at: value.location, transform: transform, onSelectPin: onSelectPin)
                        }
                )
                .accessibilityHidden(true)
        }
    }

    private func handleTap(at location: CGPoint, transform: PinoutTransform, onSelectPin: (String) -> Void) {
        let layoutPoint = transform.inversePoint(location)

        if let hitPin = geometry.pins.first(where: { $0.hitRect.contains(layoutPoint) }) {
            select(hitPin.pinName, onSelectPin: onSelectPin)
            return
        }

        if let pad = geometry.exposedPad, pad.rect.contains(layoutPoint) {
            select(pad.pinName, onSelectPin: onSelectPin)
            return
        }

        var closestName: String?
        var closestDistanceSq: CGFloat = 34.0 * 34.0

        for pin in geometry.pins {
            let stubCenter = transform.point(PinPoint(x: pin.stubRect.midX, y: pin.stubRect.midY))
            let labelPos = transform.point(pin.labelAnchor)
            let bestPinDist = min(distanceSquared(location, stubCenter), distanceSquared(location, labelPos))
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
            select(closestName, onSelectPin: onSelectPin)
        }
    }

    private func select(_ name: String, onSelectPin: (String) -> Void) {
        guard name != selectedPinName else { return }
        triggerSelectionHaptic()
        onSelectPin(name)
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
    private func accessibilityPinTargets(transform: PinoutTransform, onSelectPin: @escaping (String) -> Void) -> some View {
        ForEach(geometry.pins) { pin in
            let rect = transform.rect(pin.hitRect)
            let pinType = pinDefinitions[pin.pinName]?.type.rawValue ?? "other"
            let isSelected = selectedPinName == pin.pinName
            Color.clear
                .frame(width: max(rect.width, 24), height: max(rect.height, 24))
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
                .frame(width: max(rect.width, 44), height: max(rect.height, 44))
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
}
