import SwiftUI
import UIKit

struct PinoutTouchActions {
    let onDoubleTap: @MainActor (CGPoint) -> Void
    let onPan: @MainActor (CGSize) -> Void
    let onPinch: @MainActor (CGFloat, CGPoint) -> Void
}

struct PinoutTouchLayer: UIViewRepresentable {
    let onTap: @MainActor (CGPoint) -> Void
    let actions: PinoutTouchActions

    func makeCoordinator() -> Coordinator {
        Coordinator(onTap: onTap, actions: actions)
    }

    func makeUIView(context: Context) -> UIView {
        let view = UIView()
        view.backgroundColor = .clear
        view.isMultipleTouchEnabled = true
        view.isAccessibilityElement = false
        view.accessibilityElementsHidden = true

        let coordinator = context.coordinator
        let tap = UITapGestureRecognizer(target: coordinator, action: #selector(Coordinator.tapped(_:)))
        let doubleTap = UITapGestureRecognizer(target: coordinator, action: #selector(Coordinator.doubleTapped(_:)))
        doubleTap.numberOfTapsRequired = 2
        let pan = UIPanGestureRecognizer(target: coordinator, action: #selector(Coordinator.panned(_:)))
        let pinch = UIPinchGestureRecognizer(target: coordinator, action: #selector(Coordinator.pinched(_:)))
        for recognizer in [tap, doubleTap, pan, pinch] {
            recognizer.delegate = coordinator
            view.addGestureRecognizer(recognizer)
        }
        return view
    }

    func updateUIView(_ uiView: UIView, context: Context) {
        context.coordinator.onTap = onTap
        context.coordinator.actions = actions
    }

    @MainActor
    final class Coordinator: NSObject, UIGestureRecognizerDelegate {
        var onTap: @MainActor (CGPoint) -> Void
        var actions: PinoutTouchActions

        init(onTap: @escaping @MainActor (CGPoint) -> Void, actions: PinoutTouchActions) {
            self.onTap = onTap
            self.actions = actions
        }

        @objc func tapped(_ recognizer: UITapGestureRecognizer) {
            onTap(recognizer.location(in: recognizer.view))
        }

        @objc func doubleTapped(_ recognizer: UITapGestureRecognizer) {
            actions.onDoubleTap(recognizer.location(in: recognizer.view))
        }

        @objc func panned(_ recognizer: UIPanGestureRecognizer) {
            guard recognizer.state == .changed || recognizer.state == .ended else { return }
            let translation = recognizer.translation(in: recognizer.view)
            recognizer.setTranslation(.zero, in: recognizer.view)
            actions.onPan(CGSize(width: translation.x, height: translation.y))
        }

        @objc func pinched(_ recognizer: UIPinchGestureRecognizer) {
            guard recognizer.state == .changed, recognizer.numberOfTouches >= 2 else { return }
            let scale = recognizer.scale
            recognizer.scale = 1
            actions.onPinch(scale, recognizer.location(in: recognizer.view))
        }

        func gestureRecognizer(
            _ gestureRecognizer: UIGestureRecognizer,
            shouldRecognizeSimultaneouslyWith otherGestureRecognizer: UIGestureRecognizer
        ) -> Bool {
            gestureRecognizer.view === otherGestureRecognizer.view
        }
    }
}
