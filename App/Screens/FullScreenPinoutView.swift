import SwiftUI
import PinOneKit

struct FullScreenPinoutView: View {
    let part: PartRecord
    let variant: PartVariant
    @Binding var selectedPinName: String?
    let highlightedPinNumbers: Set<String>?
    let highlightExposedPad: Bool
    let initialZoom: CGFloat
    let onReady: (@MainActor () -> Void)?

    @Environment(\.dismiss) private var dismiss
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    @State private var settledZoom: CGFloat = 1.0
    @State private var settledOffset: CGSize = .zero
    @State private var liveMagnification: CGFloat = 1.0
    @State private var livePinchAnchor: CGPoint?
    @State private var liveDrag: CGSize = .zero
    @State private var didApplyInitialZoom = false

    private let geometry: PinoutGeometry
    private let minZoom: CGFloat = 1.0
    private let maxZoom: CGFloat = 6.0
    private let canvasPadding: CGFloat = 10

    init(
        part: PartRecord,
        variant: PartVariant,
        selectedPinName: Binding<String?>,
        highlightedPinNumbers: Set<String>? = nil,
        highlightExposedPad: Bool = false,
        initialZoom: CGFloat = 1.0,
        onReady: (@MainActor () -> Void)? = nil
    ) {
        self.part = part
        self.variant = variant
        self._selectedPinName = selectedPinName
        self.highlightedPinNumbers = highlightedPinNumbers
        self.highlightExposedPad = highlightExposedPad
        self.initialZoom = initialZoom
        self.onReady = onReady
        self.geometry = PinLayout.layout(for: variant)
    }

    var body: some View {
        VStack(spacing: 0) {
            topBar
            Divider().overlay(Palette.border)

            GeometryReader { proxy in
                let size = proxy.size
                let zoom = effectiveZoom
                let offset = effectiveOffset(in: size, zoom: zoom)

                PinoutCanvas(
                    variant: variant,
                    partName: part.name,
                    pinDefinitions: part.pins,
                    style: .detail,
                    selectedPinName: selectedPinName,
                    highlightedPinNumbers: highlightedPinNumbers,
                    highlightExposedPad: highlightExposedPad,
                    zoomScale: zoom,
                    panOffset: offset,
                    onSelectPin: { name in
                        selectedPinName = name
                    },
                    onDoubleTap: { location in
                        handleDoubleTap(at: location, in: size)
                    }
                )
                .frame(width: size.width, height: size.height)
                .clipped()
                .simultaneousGesture(magnifyGesture(in: size))
                .simultaneousGesture(dragGesture(in: size))
                .onChange(of: size, initial: true) { _, newSize in
                    applyInitialZoomIfNeeded(for: newSize)
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(Palette.background)

            bottomCard
                .padding(.horizontal, 16)
                .padding(.top, 8)
                .padding(.bottom, 16)
                .background(Palette.background)
        }
        .background(Palette.background.ignoresSafeArea())
    }

    private var effectiveZoom: CGFloat {
        min(maxZoom, max(minZoom, settledZoom * liveMagnification))
    }

    private func effectiveOffset(in size: CGSize, zoom: CGFloat) -> CGSize {
        let ratio = settledZoom > 0 ? (zoom / settledZoom) : 1.0
        var anchorDeltaX: CGFloat = 0
        var anchorDeltaY: CGFloat = 0
        if let anchor = livePinchAnchor {
            let dx = anchor.x - size.width * 0.5
            let dy = anchor.y - size.height * 0.5
            anchorDeltaX = dx * (1.0 - ratio)
            anchorDeltaY = dy * (1.0 - ratio)
        }
        let raw = CGSize(
            width: settledOffset.width * ratio + anchorDeltaX + liveDrag.width,
            height: settledOffset.height * ratio + anchorDeltaY + liveDrag.height
        )
        return PinoutTransform.clampOffset(
            raw,
            size: size,
            bounds: geometry.bounds,
            padding: canvasPadding,
            zoomScale: zoom
        )
    }

    private func magnifyGesture(in size: CGSize) -> some Gesture {
        MagnifyGesture()
            .onChanged { value in
                liveMagnification = value.magnification
                livePinchAnchor = value.startLocation
            }
            .onEnded { _ in
                let finalZoom = effectiveZoom
                let finalOffset = effectiveOffset(in: size, zoom: finalZoom)
                settledZoom = finalZoom
                settledOffset = CGSize(
                    width: finalOffset.width - liveDrag.width,
                    height: finalOffset.height - liveDrag.height
                )
                liveMagnification = 1.0
                livePinchAnchor = nil
            }
    }

    private func dragGesture(in size: CGSize) -> some Gesture {
        DragGesture(minimumDistance: 6)
            .onChanged { value in
                liveDrag = value.translation
            }
            .onEnded { _ in
                let zoom = effectiveZoom
                if livePinchAnchor == nil {
                    settledOffset = effectiveOffset(in: size, zoom: zoom)
                } else {
                    let ratio = zoom / settledZoom
                    settledOffset.width += liveDrag.width / ratio
                    settledOffset.height += liveDrag.height / ratio
                }
                liveDrag = .zero
            }
    }

    private func handleDoubleTap(at location: CGPoint, in size: CGSize) {
        let update = {
            if settledZoom > 1.05 {
                settledZoom = 1.0
                settledOffset = .zero
            } else {
                let targetZoom: CGFloat = 3.0
                let currentTransform = PinoutTransform(
                    size: size,
                    bounds: geometry.bounds,
                    padding: canvasPadding,
                    zoomScale: settledZoom,
                    panOffset: settledOffset
                )
                let layoutPoint = currentTransform.inversePoint(location)
                settledZoom = targetZoom
                settledOffset = PinoutTransform.panOffsetToCenter(
                    layoutPoint: layoutPoint,
                    in: size,
                    bounds: geometry.bounds,
                    padding: canvasPadding,
                    zoomScale: targetZoom
                )
            }
            liveMagnification = 1.0
            livePinchAnchor = nil
            liveDrag = .zero
        }

        if reduceMotion {
            update()
        } else {
            withAnimation(.smooth(duration: 0.32)) {
                update()
            }
        }
    }

    private func resetZoom() {
        let update = {
            settledZoom = 1.0
            settledOffset = .zero
            liveMagnification = 1.0
            livePinchAnchor = nil
            liveDrag = .zero
        }
        if reduceMotion {
            update()
        } else {
            withAnimation(.smooth(duration: 0.32)) {
                update()
            }
        }
    }

    private func applyInitialZoomIfNeeded(for size: CGSize) {
        guard !didApplyInitialZoom, size.width > 10, size.height > 10 else { return }
        didApplyInitialZoom = true

        let clampedZoom = min(maxZoom, max(minZoom, initialZoom))
        if clampedZoom > 1.01 {
            settledZoom = clampedZoom
            let focusPin = selectedPinName.flatMap { name in
                geometry.pins.first(where: { $0.pinName == name })
            } ?? geometry.pins.first
            if let focusPin {
                let focusPoint = PinPoint(
                    x: (focusPin.stubRect.midX + focusPin.labelAnchor.x) * 0.5,
                    y: (focusPin.stubRect.midY + focusPin.labelAnchor.y) * 0.5
                )
                settledOffset = PinoutTransform.panOffsetToCenter(
                    layoutPoint: focusPoint,
                    in: size,
                    bounds: geometry.bounds,
                    padding: canvasPadding,
                    zoomScale: clampedZoom
                )
            }
        }

        if let onReady {
            Task {
                try? await Task.sleep(for: .milliseconds(200))
                onReady()
            }
        }
    }

    private var topBar: some View {
        HStack(spacing: 10) {
            VStack(alignment: .leading, spacing: 2) {
                Text(part.name)
                    .font(.headline.weight(.bold))
                    .foregroundStyle(Palette.primaryText)
                    .fixedSize(horizontal: false, vertical: true)
                Text(variant.label)
                    .font(.system(.caption, design: .monospaced))
                    .foregroundStyle(Palette.secondaryText)
                    .fixedSize(horizontal: false, vertical: true)
            }

            Spacer(minLength: 8)

            if effectiveZoom > 1.05 {
                Button {
                    resetZoom()
                } label: {
                    Text(String(format: "%.1f×", effectiveZoom))
                        .font(.system(.caption, design: .monospaced).weight(.semibold))
                        .foregroundStyle(Palette.neonRed)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 6)
                        .background(Palette.neonRedSoft)
                        .clipShape(Capsule())
                        .frame(minWidth: 44, minHeight: 44)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Reset zoom to 1x")
            }

            Button {
                dismiss()
            } label: {
                Image(systemName: "xmark")
                    .font(.body.weight(.semibold))
                    .foregroundStyle(Palette.primaryText)
                    .frame(width: 34, height: 34)
                    .background(Palette.surface)
                    .clipShape(Circle())
                    .overlay(
                        Circle()
                            .stroke(Palette.border, lineWidth: 1)
                    )
                    .frame(minWidth: 44, minHeight: 44)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Close full-screen pinout")
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 6)
        .background(Palette.background)
    }

    private var bottomCard: some View {
        SelectedPinCard(
            part: part,
            variant: variant,
            selectedPinName: selectedPinName,
            emptyHint: "Pinch to zoom, double-tap for 3×, or tap any pin."
        )
        .frame(minHeight: 84, alignment: .top)
    }
}
