import SwiftUI
import UIKit
import UniformTypeIdentifiers
import PinOneKit

struct PinoutPDFShareItem: Transferable, Sendable {
    let part: PartRecord
    let variant: PartVariant
    let datasheetPage: Int?
    let dataVersion: String

    static var transferRepresentation: some TransferRepresentation {
        DataRepresentation(exportedContentType: .pdf) { item in
            let data = await MainActor.run {
                PinoutPDFCardRenderer.pdfData(
                    part: item.part,
                    variant: item.variant,
                    datasheetPage: item.datasheetPage,
                    dataVersion: item.dataVersion
                )
            }
            guard !data.isEmpty else {
                throw PinoutShareError.renderFailed
            }
            return data
        }
    }
}

@MainActor
enum PinoutPDFCardRenderer {
    private static let pageRect = CGRect(x: 0, y: 0, width: 595.2, height: 841.8)
    private static let margin: CGFloat = 36
    private static let footerHeight: CGFloat = 70

    static func pdfData(
        part: PartRecord,
        variant: PartVariant,
        datasheetPage: Int?,
        dataVersion: String,
        generatedDate: Date = Date()
    ) -> Data {
        let format = UIGraphicsPDFRendererFormat()
        format.documentInfo = [
            kCGPDFContextTitle as String: "\(part.name) (\(variant.package.name)) Pinout",
            kCGPDFContextCreator as String: "Pin One"
        ]
        let renderer = UIGraphicsPDFRenderer(bounds: pageRect, format: format)
        let dateFormatter = DateFormatter()
        dateFormatter.locale = Locale(identifier: "en_US_POSIX")
        dateFormatter.dateFormat = "yyyy-MM-dd"
        let printedDate = dateFormatter.string(from: generatedDate)

        let rows = buildPinRows(part: part, variant: variant)
        let contentWidth = pageRect.width - margin * 2
        let maxContentY = pageRect.height - margin - footerHeight - 10

        return renderer.pdfData { context in
            var pageNumber = 1
            beginWhitePage(context: context)
            drawFooter(
                in: context.cgContext,
                part: part,
                datasheetPage: datasheetPage,
                dataVersion: dataVersion,
                printedDate: printedDate,
                pageNumber: pageNumber
            )

            var y = drawHeader(in: context.cgContext, part: part, variant: variant, topY: margin, width: contentWidth)
            y += 12

            let drawingHeight = drawingBoxHeight(for: variant)
            let drawingRect = CGRect(x: margin, y: y, width: contentWidth, height: drawingHeight)
            PinoutPDFVectorDrawing.drawPinoutBox(in: context.cgContext, rect: drawingRect, part: part, variant: variant)
            y = drawingRect.maxY + 14

            y = drawTableHeader(in: context.cgContext, topY: y, width: contentWidth)

            let descFont = UIFont.systemFont(ofSize: 8.5, weight: .regular)
            let descWidth = contentWidth - 210
            let descAttrs: [NSAttributedString.Key: Any] = [
                .font: descFont,
                .foregroundColor: UIColor.black
            ]

            for (index, row) in rows.enumerated() {
                let measured = (row.description as NSString).boundingRect(
                    with: CGSize(width: descWidth, height: 240),
                    options: [.usesLineFragmentOrigin, .usesFontLeading],
                    attributes: descAttrs,
                    context: nil
                )
                let rowHeight = max(17, ceil(measured.height) + 7)

                if y + rowHeight > maxContentY {
                    pageNumber += 1
                    beginWhitePage(context: context)
                    drawFooter(
                        in: context.cgContext,
                        part: part,
                        datasheetPage: datasheetPage,
                        dataVersion: dataVersion,
                        printedDate: printedDate,
                        pageNumber: pageNumber
                    )
                    y = drawContinuationHeader(part: part, variant: variant, topY: margin, width: contentWidth)
                    y += 10
                    y = drawTableHeader(in: context.cgContext, topY: y, width: contentWidth)
                }

                drawTableRow(
                    in: context.cgContext,
                    row: row,
                    rowIndex: index,
                    topY: y,
                    width: contentWidth,
                    height: rowHeight,
                    descAttrs: descAttrs
                )
                y += rowHeight
            }
        }
    }

    private struct PinTableRow {
        let number: String
        let name: String
        let type: String
        let description: String
    }

    private static func buildPinRows(part: PartRecord, variant: PartVariant) -> [PinTableRow] {
        var rows = variant.pins.map { pin -> PinTableRow in
            let info = part.pins[pin.name]
            return PinTableRow(
                number: pin.n,
                name: pin.name,
                type: (info?.type.rawValue ?? "other").uppercased(),
                description: info?.desc ?? ""
            )
        }
        if let padName = variant.package.exposedPad {
            let padLabel = variant.package.family == .single ? "TAB" : "EP"
            let info = part.pins[padName]
            rows.append(
                PinTableRow(
                    number: padLabel,
                    name: padName,
                    type: (info?.type.rawValue ?? "thermal").uppercased(),
                    description: info?.desc ?? ""
                )
            )
        }
        return rows
    }

    private static func beginWhitePage(context: UIGraphicsPDFRendererContext) {
        context.beginPage()
        let cg = context.cgContext
        cg.setFillColor(UIColor.white.cgColor)
        cg.fill(pageRect)
    }

    private static func drawHeader(in cg: CGContext, part: PartRecord, variant: PartVariant, topY: CGFloat, width: CGFloat) -> CGFloat {
        let leftWidth = width * 0.66
        let rightWidth = width - leftWidth - 12
        let rightX = margin + leftWidth + 12

        let titleAttrs: [NSAttributedString.Key: Any] = [
            .font: UIFont.systemFont(ofSize: 20, weight: .bold),
            .foregroundColor: UIColor.black
        ]
        let mfgAttrs: [NSAttributedString.Key: Any] = [
            .font: UIFont.systemFont(ofSize: 10.5, weight: .medium),
            .foregroundColor: UIColor(white: 0.25, alpha: 1.0)
        ]
        let summaryAttrs: [NSAttributedString.Key: Any] = [
            .font: UIFont.systemFont(ofSize: 9, weight: .regular),
            .foregroundColor: UIColor(white: 0.35, alpha: 1.0)
        ]

        (part.name as NSString).draw(in: CGRect(x: margin, y: topY, width: leftWidth, height: 26), withAttributes: titleAttrs)
        (part.manufacturer as NSString).draw(in: CGRect(x: margin, y: topY + 25, width: leftWidth, height: 15), withAttributes: mfgAttrs)
        (part.summary as NSString).draw(in: CGRect(x: margin, y: topY + 40, width: leftWidth, height: 14), withAttributes: summaryAttrs)

        let rightStyle = NSMutableParagraphStyle()
        rightStyle.alignment = .right
        let pkgAttrs: [NSAttributedString.Key: Any] = [
            .font: UIFont.monospacedSystemFont(ofSize: 12.5, weight: .bold),
            .foregroundColor: UIColor.black,
            .paragraphStyle: rightStyle
        ]
        let pkgSubAttrs: [NSAttributedString.Key: Any] = [
            .font: UIFont.monospacedSystemFont(ofSize: 9, weight: .medium),
            .foregroundColor: UIColor(white: 0.3, alpha: 1.0),
            .paragraphStyle: rightStyle
        ]

        (variant.package.name as NSString).draw(in: CGRect(x: rightX, y: topY + 2, width: rightWidth, height: 18), withAttributes: pkgAttrs)
        let pinMeta = variant.label == variant.package.name
            ? "\(variant.package.count) pins"
            : "\(variant.label) • \(variant.package.count) pins"
        (pinMeta as NSString).draw(in: CGRect(x: rightX, y: topY + 21, width: rightWidth, height: 14), withAttributes: pkgSubAttrs)

        if let markings = variant.marking, !markings.isEmpty {
            let markingLine = "Marking: \(markings.joined(separator: ", "))"
            (markingLine as NSString).draw(in: CGRect(x: rightX, y: topY + 36, width: rightWidth, height: 14), withAttributes: pkgSubAttrs)
        }

        let bottomY = topY + 58
        cg.setStrokeColor(UIColor(white: 0.78, alpha: 1.0).cgColor)
        cg.setLineWidth(0.75)
        cg.move(to: CGPoint(x: margin, y: bottomY))
        cg.addLine(to: CGPoint(x: margin + width, y: bottomY))
        cg.strokePath()
        return bottomY
    }

    private static func drawContinuationHeader(part: PartRecord, variant: PartVariant, topY: CGFloat, width: CGFloat) -> CGFloat {
        let attrs: [NSAttributedString.Key: Any] = [
            .font: UIFont.systemFont(ofSize: 12, weight: .bold),
            .foregroundColor: UIColor.black
        ]
        let text = "\(part.name) — \(variant.package.name) (continued)"
        (text as NSString).draw(in: CGRect(x: margin, y: topY, width: width, height: 18), withAttributes: attrs)
        return topY + 18
    }

    private static func drawingBoxHeight(for variant: PartVariant) -> CGFloat {
        switch variant.package.family {
        case .quad:
            return 236
        case .dual:
            let rows = (variant.package.count + 1) / 2
            return min(230, max(155, CGFloat(rows) * 14 + 48))
        case .sot, .single, .grid:
            return 175
        }
    }

    private static func drawTableHeader(in cg: CGContext, topY: CGFloat, width: CGFloat) -> CGFloat {
        let headerHeight: CGFloat = 18
        let rect = CGRect(x: margin, y: topY, width: width, height: headerHeight)
        cg.setFillColor(UIColor(white: 0.92, alpha: 1.0).cgColor)
        cg.fill(rect)
        cg.setStrokeColor(UIColor(white: 0.72, alpha: 1.0).cgColor)
        cg.setLineWidth(0.6)
        cg.stroke(rect)

        let attrs: [NSAttributedString.Key: Any] = [
            .font: UIFont.monospacedSystemFont(ofSize: 7.5, weight: .bold),
            .foregroundColor: UIColor.black
        ]
        ("PIN" as NSString).draw(at: CGPoint(x: margin + 4, y: topY + 4), withAttributes: attrs)
        ("NAME" as NSString).draw(at: CGPoint(x: margin + 44, y: topY + 4), withAttributes: attrs)
        ("TYPE" as NSString).draw(at: CGPoint(x: margin + 140, y: topY + 4), withAttributes: attrs)
        ("DESCRIPTION" as NSString).draw(at: CGPoint(x: margin + 206, y: topY + 4), withAttributes: attrs)
        return topY + headerHeight
    }

    private static func drawTableRow(
        in cg: CGContext,
        row: PinTableRow,
        rowIndex: Int,
        topY: CGFloat,
        width: CGFloat,
        height: CGFloat,
        descAttrs: [NSAttributedString.Key: Any]
    ) {
        if rowIndex % 2 == 1 {
            cg.setFillColor(UIColor(white: 0.975, alpha: 1.0).cgColor)
            cg.fill(CGRect(x: margin, y: topY, width: width, height: height))
        }

        let numAttrs: [NSAttributedString.Key: Any] = [
            .font: UIFont.monospacedSystemFont(ofSize: 8.5, weight: .bold),
            .foregroundColor: UIColor.black
        ]
        let typeAttrs: [NSAttributedString.Key: Any] = [
            .font: UIFont.monospacedSystemFont(ofSize: 7.5, weight: .semibold),
            .foregroundColor: UIColor(white: 0.3, alpha: 1.0)
        ]

        (row.number as NSString).draw(in: CGRect(x: margin + 4, y: topY + 3, width: 38, height: height - 4), withAttributes: numAttrs)
        (row.name as NSString).draw(in: CGRect(x: margin + 44, y: topY + 3, width: 92, height: height - 4), withAttributes: numAttrs)
        (row.type as NSString).draw(in: CGRect(x: margin + 140, y: topY + 4, width: 62, height: height - 4), withAttributes: typeAttrs)
        (row.description as NSString).draw(in: CGRect(x: margin + 206, y: topY + 3, width: width - 210, height: height - 4), withAttributes: descAttrs)

        cg.setStrokeColor(UIColor(white: 0.85, alpha: 1.0).cgColor)
        cg.setLineWidth(0.5)
        cg.move(to: CGPoint(x: margin, y: topY + height))
        cg.addLine(to: CGPoint(x: margin + width, y: topY + height))
        cg.strokePath()
    }

    private static func drawFooter(
        in cg: CGContext,
        part: PartRecord,
        datasheetPage: Int?,
        dataVersion: String,
        printedDate: String,
        pageNumber: Int
    ) {
        let width = pageRect.width - margin * 2
        let footerTop = pageRect.height - margin - footerHeight

        cg.setStrokeColor(UIColor(white: 0.72, alpha: 1.0).cgColor)
        cg.setLineWidth(0.75)
        cg.move(to: CGPoint(x: margin, y: footerTop))
        cg.addLine(to: CGPoint(x: margin + width, y: footerTop))
        cg.strokePath()

        let checkAttrs: [NSAttributedString.Key: Any] = [
            .font: UIFont.systemFont(ofSize: 8, weight: .bold),
            .foregroundColor: UIColor.black
        ]
        let metaAttrs: [NSAttributedString.Key: Any] = [
            .font: UIFont.monospacedSystemFont(ofSize: 7.5, weight: .regular),
            .foregroundColor: UIColor(white: 0.25, alpha: 1.0)
        ]
        let linkAttrs: [NSAttributedString.Key: Any] = [
            .font: UIFont.monospacedSystemFont(ofSize: 7, weight: .regular),
            .foregroundColor: UIColor(white: 0.3, alpha: 1.0)
        ]

        let checkLine = "Check level: \(ProvenanceStatus.checkLevelWords(for: part.provenance.status))"
        (checkLine as NSString).draw(in: CGRect(x: margin, y: footerTop + 5, width: width, height: 14), withAttributes: checkAttrs)

        var dsTokens: [String] = []
        if let doc = part.datasheet.doc { dsTokens.append(doc) }
        if let rev = part.datasheet.rev { dsTokens.append("Rev \(rev)") }
        if let date = part.datasheet.date { dsTokens.append(date) }
        if let datasheetPage { dsTokens.append("Page \(datasheetPage)") }
        let dsLine = dsTokens.isEmpty
            ? "Source: Manufacturer datasheet"
            : "Source: \(dsTokens.joined(separator: " • "))"
        (dsLine as NSString).draw(in: CGRect(x: margin, y: footerTop + 20, width: width, height: 13), withAttributes: metaAttrs)

        let sourceURL = DatasheetLink.url(from: part.datasheet.url, page: datasheetPage)?.absoluteString ?? part.datasheet.url
        ("Link: \(sourceURL)" as NSString).draw(in: CGRect(x: margin, y: footerTop + 34, width: width, height: 13), withAttributes: linkAttrs)

        let leftMeta = "Pin One • Data: \(dataVersion) • Extracted: \(part.provenance.extractedAt) • Printed: \(printedDate)"
        (leftMeta as NSString).draw(in: CGRect(x: margin, y: footerTop + 50, width: width - 60, height: 13), withAttributes: metaAttrs)

        let rightStyle = NSMutableParagraphStyle()
        rightStyle.alignment = .right
        let pageAttrs: [NSAttributedString.Key: Any] = [
            .font: UIFont.monospacedSystemFont(ofSize: 7.5, weight: .semibold),
            .foregroundColor: UIColor(white: 0.25, alpha: 1.0),
            .paragraphStyle: rightStyle
        ]
        ("Page \(pageNumber)" as NSString).draw(in: CGRect(x: margin + width - 60, y: footerTop + 50, width: 60, height: 13), withAttributes: pageAttrs)
    }
}

struct DemoPDFCardPreviewScreen: View {
    let model: AppModel
    let partId: String
    let variantId: String?

    @State private var renderedImage: UIImage?

    var body: some View {
        ZStack {
            Color(white: 0.12).ignoresSafeArea()
            if let renderedImage {
                Image(uiImage: renderedImage)
                    .resizable()
                    .scaledToFit()
                    .shadow(color: .black.opacity(0.4), radius: 12)
                    .padding(16)
            } else {
                ProgressView()
                    .tint(Palette.neonRed)
            }
        }
        .navigationBarHidden(true)
        .task(id: "\(partId)-\(variantId ?? "")") {
            if case .loaded(let part) = await model.loadPartResult(id: partId) {
                let variant = variantId.flatMap { id in part.variants.first(where: { $0.id == id }) }
                    ?? part.variants.first
                if let variant {
                    let data = PinoutPDFCardRenderer.pdfData(
                        part: part,
                        variant: variant,
                        datasheetPage: model.effectiveDatasheetPage(for: variant),
                        dataVersion: model.currentDataVersion
                    )
                    renderedImage = Self.renderFirstPage(pdfData: data)
                }
            }
            if model.demoConfig.isDemo {
                try? await Task.sleep(for: .milliseconds(200))
                model.markDemoReady()
            }
        }
    }

    private static func renderFirstPage(pdfData: Data) -> UIImage? {
        guard let provider = CGDataProvider(data: pdfData as CFData),
              let pdf = CGPDFDocument(provider),
              let page = pdf.page(at: 1) else {
            return nil
        }
        let mediaBox = page.getBoxRect(.mediaBox)
        let scale: CGFloat = 2.0
        let outputSize = CGSize(width: mediaBox.width * scale, height: mediaBox.height * scale)
        let renderer = UIGraphicsImageRenderer(size: outputSize)
        return renderer.image { context in
            let cg = context.cgContext
            cg.setFillColor(UIColor.white.cgColor)
            cg.fill(CGRect(origin: .zero, size: outputSize))
            cg.translateBy(x: 0, y: outputSize.height)
            cg.scaleBy(x: scale, y: -scale)
            cg.drawPDFPage(page)
        }
    }
}
