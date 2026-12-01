#if os(tvOS)
import DeadSheetsKit
import QuartzCore
import SwiftUI
import UIKit

/// How much of the lead sheet fills the screen. Pressing the remote steps through them; Back steps back.
enum SheetZoom: CaseIterable {
    /// The page's width beside the lyrics.
    case fit
    /// The full width of the screen.
    case fill
    /// Twice that, panned around with the remote.
    case close

    var next: SheetZoom {
        switch self {
        case .fit: .fill
        case .fill: .close
        case .close: .fit
        }
    }

    var previous: SheetZoom? {
        switch self {
        case .fit: nil
        case .fill: .fit
        case .close: .fill
        }
    }
}

/// Lets the screen move the sheet in the steps the remote asks for.
final class SheetViewport {
    fileprivate weak var scrollView: SheetScrollView?

    func scroll(_ direction: MoveCommandDirection) {
        scrollView?.scroll(direction)
    }
}

/// A lead sheet drawn from its PDF, sharp at every zoom level.
struct ZoomableSheet: View, Animatable {
    let url: URL
    var magnification: CGFloat
    let viewport: SheetViewport

    var animatableData: CGFloat {
        get { magnification }
        set { magnification = newValue }
    }

    var body: some View {
        SheetRepresentable(url: url, magnification: magnification, viewport: viewport)
    }
}

private struct SheetRepresentable: UIViewRepresentable {
    let url: URL
    let magnification: CGFloat
    let viewport: SheetViewport

    func makeUIView(context: Context) -> SheetScrollView {
        let view = SheetScrollView(url: url)
        viewport.scrollView = view
        return view
    }

    func updateUIView(_ view: SheetScrollView, context: Context) {
        view.magnification = magnification
    }
}

final class SheetScrollView: UIScrollView, UIScrollViewDelegate {
    private let documentView = UIView()
    private let tiledLayer = CATiledLayer()
    private let drawer: SheetTileDrawer?
    var magnification: CGFloat = 1 {
        didSet {
            if magnification != oldValue { setNeedsLayout() }
        }
    }
    private var laidOutWidth: CGFloat = 0

    init(url: URL) {
        let sheet = CGPDFDocument(url as CFURL).flatMap(SheetPDFDocument.init)
        drawer = sheet.map(SheetTileDrawer.init)
        super.init(frame: .zero)

        delegate = self
        contentInsetAdjustmentBehavior = .never
        documentView.frame = CGRect(origin: .zero, size: sheet?.size ?? .zero)
        documentView.backgroundColor = .white
        addSubview(documentView)
        contentSize = documentView.bounds.size
        tiledLayer.frame = documentView.bounds
        tiledLayer.delegate = drawer
        tiledLayer.tileSize = CGSize(width: 512, height: 512)
        documentView.layer.addSublayer(tiledLayer)
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override func didMoveToWindow() {
        super.didMoveToWindow()
        let columnWidth = documentView.bounds.width
        guard let window, window.bounds.width > 0, columnWidth > 0 else { return }
        tiledLayer.contentsScale = traitCollection.displayScale
        tiledLayer.levelsOfDetailBias = max(0, Int(ceil(log2(window.bounds.width * 2 / columnWidth))))
    }

    /// Keep tiles in PDF coordinates. Both the widening column and the close-up use the same animated scale,
    /// so moving the lyrics away doesn't invalidate every tile or start a second zoom animation.
    override func layoutSubviews() {
        super.layoutSubviews()
        let width = bounds.width
        let columnWidth = documentView.bounds.width
        guard width > 0, columnWidth > 0 else { return }
        let scale = width * magnification / columnWidth
        guard width != laidOutWidth || abs(scale - zoomScale) > 0.0001 else { return }

        // On a width change keep the same staff at the top. Within the full-width view, zoom about its center.
        let anchorY = width == laidOutWidth ? bounds.height / 2 : 0
        let centerX = (contentOffset.x + laidOutWidth / 2) / zoomScale
        let anchor = (contentOffset.y + anchorY) / zoomScale
        laidOutWidth = width
        minimumZoomScale = min(minimumZoomScale, scale)
        maximumZoomScale = max(maximumZoomScale, scale)
        zoomScale = scale
        contentOffset = clamped(CGPoint(x: centerX * scale - width / 2, y: anchor * scale - anchorY))
    }

    func scroll(_ direction: MoveCommandDirection) {
        var offset = contentOffset
        switch direction {
        case .up: offset.y -= bounds.height * 0.6
        case .down: offset.y += bounds.height * 0.6
        case .left: offset.x -= bounds.width * 0.6
        case .right: offset.x += bounds.width * 0.6
        @unknown default: return
        }
        setContentOffset(clamped(offset), animated: !UIAccessibility.isReduceMotionEnabled)
    }

    private func clamped(_ point: CGPoint) -> CGPoint {
        CGPoint(
            x: min(max(0, point.x), max(0, contentSize.width - bounds.width)),
            y: min(max(0, point.y), max(0, contentSize.height - bounds.height))
        )
    }

    func viewForZooming(in scrollView: UIScrollView) -> UIView? {
        documentView
    }
}

/// CATiledLayer calls its delegate on background threads.
nonisolated private final class SheetTileDrawer: NSObject, CALayerDelegate {
    private let sheet: SheetPDFDocument
    private let lock = NSLock()

    init(sheet: SheetPDFDocument) {
        self.sheet = sheet
    }

    func draw(_ layer: CALayer, in context: CGContext) {
        // Multiple tiles can arrive at once. Core Graphics requires exclusive access to the PDF document.
        lock.withLock { sheet.draw(in: context) }
    }
}
#endif
