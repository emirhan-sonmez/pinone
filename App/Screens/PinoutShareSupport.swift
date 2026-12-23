import SwiftUI
import UIKit
import UniformTypeIdentifiers
import PinOneKit

enum PinoutShareError: Error, Sendable {
    case renderFailed
}

struct PinoutShareItem: Transferable, Sendable {
    let part: PartRecord
    let variant: PartVariant

    static var transferRepresentation: some TransferRepresentation {
        DataRepresentation(exportedContentType: .png) { item in
            let data = await MainActor.run {
                PinoutShareRenderer.pngData(part: item.part, variant: item.variant)
            }
            guard let data else {
                throw PinoutShareError.renderFailed
            }
            return data
        }
    }
}

@MainActor
enum PinoutShareRenderer {
    static func pngData(part: PartRecord, variant: PartVariant) -> Data? {
        let card = PinoutExportCard(part: part, variant: variant)
        let renderer = ImageRenderer(content: card)
        renderer.scale = 2.0
        renderer.isOpaque = true
        return renderer.uiImage?.pngData()
    }
}

private struct PinoutExportCard: View {
    let part: PartRecord
    let variant: PartVariant

    private var canvasHeight: CGFloat {
        switch variant.package.family {
        case .quad:
            return 520
        case .dual:
            let rows = (variant.package.count + 1) / 2
            return min(580, max(320, CGFloat(rows) * 34 + 72))
        case .sot:
            return 340
        case .single:
            return 360
        case .grid:
            return 380
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(alignment: .firstTextBaseline, spacing: 10) {
                VStack(alignment: .leading, spacing: 3) {
                    Text(part.name)
                        .font(.system(size: 28, weight: .bold))
                        .foregroundStyle(Palette.primaryText)
                    Text(part.manufacturer)
                        .font(.system(size: 13, weight: .medium))
                        .foregroundStyle(Palette.secondaryText)
                }
                Spacer()
                Text(variant.package.name)
                    .font(.system(size: 14, weight: .semibold, design: .monospaced))
                    .foregroundStyle(Palette.neonRed)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 5)
                    .background(Palette.neonRedSoft)
                    .clipShape(Capsule())
            }

            PinoutCanvas(
                variant: variant,
                partName: part.name,
                pinDefinitions: part.pins,
                style: .detail
            )
            .frame(width: 552, height: canvasHeight)
            .background(Palette.background)

            HStack {
                if variant.label != variant.package.name {
                    Text(variant.label)
                        .font(.system(size: 12, weight: .medium, design: .monospaced))
                        .foregroundStyle(Palette.tertiaryText)
                }
                if !(part.provenance.status?.isConfirmed ?? false) {
                    Text("Unconfirmed, check the datasheet")
                        .font(.system(size: 12, weight: .medium))
                        .foregroundStyle(Palette.warning)
                }
                Spacer()
                Text("Pin One")
                    .font(.system(size: 12, weight: .semibold, design: .monospaced))
                    .foregroundStyle(Palette.tertiaryText)
            }
        }
        .padding(24)
        .frame(width: 600)
        .background(Palette.background)
    }
}
