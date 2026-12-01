import CoreGraphics

/// A continuous, top-down column of PDF pages, each fitted to the same reading width.
public struct SheetPDFDocument {
    private struct Page {
        let pdf: CGPDFPage
        let frame: CGRect
        let transform: CGAffineTransform
    }

    public let size: CGSize
    private let pages: [Page]

    public init?(_ document: CGPDFDocument) {
        var pages: [Page] = []
        for index in 0..<document.numberOfPages {
            guard let page = document.page(at: index + 1) else { continue }
            let box = page.getBoxRect(.cropBox).intersection(page.getBoxRect(.mediaBox))
            guard !box.isEmpty else { continue }
            let sideways = !page.rotationAngle.isMultiple(of: 180)
            let width = sideways ? box.height : box.width
            let height = sideways ? box.width : box.height
            let columnWidth = pages.last?.frame.width ?? width
            let top = pages.last.map { $0.frame.maxY + 6 } ?? 0
            let scale = columnWidth / width
            let frame = CGRect(x: 0, y: top, width: columnWidth, height: height * scale)
            let crop = page.getDrawingTransform(
                .cropBox, rect: CGRect(x: 0, y: 0, width: width, height: height), rotate: 0, preserveAspectRatio: true)
            pages.append(Page(pdf: page, frame: frame, transform: crop.concatenating(CGAffineTransform(scaleX: scale, y: scale))))
        }
        guard let last = pages.last else { return nil }
        self.pages = pages
        size = CGSize(width: last.frame.width, height: last.frame.maxY)
    }

    /// Draw only the pages touched by this tile. The drawing transform respects each page's crop origin and rotation.
    public func draw(in context: CGContext) {
        let tile = context.boundingBoxOfClipPath
        context.saveGState()
        context.setFillColor(CGColor(gray: 0.85, alpha: 1))
        context.fill(tile)
        context.setFillColor(CGColor(gray: 1, alpha: 1))
        for page in pages {
            let frame = page.frame
            if frame.minY >= tile.maxY { break }
            guard frame.intersects(tile) else { continue }
            context.saveGState()
            context.clip(to: frame)
            context.fill(frame)
            context.translateBy(x: 0, y: frame.maxY)
            context.scaleBy(x: 1, y: -1)
            context.concatenate(page.transform)
            context.drawPDFPage(page.pdf)
            context.restoreGState()
        }
        context.restoreGState()
    }
}
