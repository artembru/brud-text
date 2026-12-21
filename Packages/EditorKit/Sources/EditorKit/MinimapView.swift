import AppKit

/// A narrow overview of the document beside the text: one bar per line,
/// its length and indent following the text, with the visible part marked.
/// Clicking or dragging scrolls there. Only the lines in the minimap's own
/// height are drawn, so a 10 MB file costs no more than a short one.
@MainActor
final class MinimapView: NSView {
    weak var textView: NSTextView?
    var lineIndex: () -> LineIndex = { LineIndex(text: "") }
    var barColor: NSColor = .tertiaryLabelColor
    var headingColor: NSColor = .secondaryLabelColor
    var viewportColor: NSColor = .labelColor.withAlphaComponent(0.08)

    override var isFlipped: Bool { true }
    override var mouseDownCanMoveWindow: Bool { false }
    override func isAccessibilityElement() -> Bool { false } // the text itself is the accessible view

    /// The first line drawn at the top, so the visible part stays in view
    /// when the document is taller than the minimap.
    private func firstDrawnLine(lineCount: Int, visibleLines _: Range<Int>) -> Int {
        let capacity = Int(bounds.height / MinimapMetrics.lineHeight)
        guard lineCount > capacity, let textView, let clip = textView.enclosingScrollView?.contentView else { return 0 }
        let scrollable = max(1, textView.frame.height - clip.bounds.height)
        let progress = min(1, max(0, clip.bounds.minY / scrollable))
        return min(lineCount - capacity, Int(progress * CGFloat(lineCount - capacity)))
    }

    override func draw(_: NSRect) {
        guard let textView, let visible = visibleLines() else { return }
        let index = lineIndex()
        let text = textView.string as NSString
        let first = firstDrawnLine(lineCount: index.lineCount, visibleLines: visible)
        let capacity = Int(bounds.height / MinimapMetrics.lineHeight) + 1
        let last = min(index.lineCount, first + capacity)

        viewportColor.setFill()
        NSRect(
            x: 0,
            y: CGFloat(visible.lowerBound - first) * MinimapMetrics.lineHeight,
            width: bounds.width,
            height: max(MinimapMetrics.lineHeight * 2, CGFloat(visible.count) * MinimapMetrics.lineHeight)
        ).fill()

        for line in first ..< last {
            let start = index.lineStarts[line]
            let end = line + 1 < index.lineCount ? index.lineStarts[line + 1] : text.length
            let sample = text.substring(with: NSRange(
                location: start,
                length: min(end - start, MinimapMetrics.maxColumns)
            ))
            let indent = sample.prefix { $0 == " " || $0 == "\t" }
                .reduce(0) { $0 + ($1 == "\t" ? 4 : 1) }
            let length = sample.trimmingCharacters(in: .whitespacesAndNewlines).count
            guard length > 0 else { continue }
            (sample.hasPrefix("#") ? headingColor : barColor).setFill()
            NSRect(
                x: MinimapMetrics.inset + CGFloat(indent) * MinimapMetrics.columnWidth,
                y: CGFloat(line - first) * MinimapMetrics.lineHeight,
                width: min(bounds.width - MinimapMetrics.inset * 2, CGFloat(length) * MinimapMetrics.columnWidth),
                height: MinimapMetrics.lineHeight - 1
            ).fill()
        }
    }

    // MARK: Navigation

    override func mouseDown(with event: NSEvent) {
        scroll(toMinimapPoint: convert(event.locationInWindow, from: nil))
    }

    override func mouseDragged(with event: NSEvent) {
        scroll(toMinimapPoint: convert(event.locationInWindow, from: nil))
    }

    /// Centres the editor on the line under the pointer.
    private func scroll(toMinimapPoint point: NSPoint) {
        guard let textView, let visible = visibleLines(), let layoutManager = textView.layoutManager else { return }
        let index = lineIndex()
        let first = firstDrawnLine(lineCount: index.lineCount, visibleLines: visible)
        let line = min(index.lineCount - 1, max(0, first + Int(point.y / MinimapMetrics.lineHeight)))
        let glyph = layoutManager.glyphIndexForCharacter(at: min(
            index.lineStarts[line],
            max(0, (textView.string as NSString).length - 1)
        ))
        let fragment = layoutManager.lineFragmentRect(forGlyphAt: glyph, effectiveRange: nil)
        let clipHeight = textView.enclosingScrollView?.contentView.bounds.height ?? 0
        textView.scroll(NSPoint(x: 0, y: max(0, fragment.midY + textView.textContainerOrigin.y - clipHeight / 2)))
        needsDisplay = true
    }

    /// The lines on screen in the editor.
    private func visibleLines() -> Range<Int>? {
        guard let textView, let layoutManager = textView.layoutManager, let container = textView.textContainer else {
            return nil
        }
        let glyphs = layoutManager.glyphRange(forBoundingRect: textView.visibleRect, in: container)
        let characters = layoutManager.characterRange(forGlyphRange: glyphs, actualGlyphRange: nil)
        let index = lineIndex()
        let firstLine = index.line(containing: characters.location)
        let lastLine = index.line(containing: max(characters.location, NSMaxRange(characters) - 1))
        return firstLine ..< lastLine + 1
    }
}

enum MinimapMetrics {
    static let width: CGFloat = 80
    static let lineHeight: CGFloat = 3
    static let columnWidth: CGFloat = 0.6
    static let maxColumns = 120
    static let inset: CGFloat = 6
}

/// The engine's view: the text's scroll view, with the minimap beside it
/// when it is on and the document is taller than the window.
final class EditorContainerView: NSView {
    let scrollView: NSScrollView
    let minimap: MinimapView
    var showsMinimap = true {
        didSet { needsLayout = true }
    }

    init(scrollView: NSScrollView, minimap: MinimapView) {
        self.scrollView = scrollView
        self.minimap = minimap
        super.init(frame: .zero)
        addSubview(scrollView)
        addSubview(minimap)
        minimap.isHidden = true
    }

    @available(*, unavailable)
    required init?(coder _: NSCoder) {
        nil
    }

    /// Whether the document is longer than one screen.
    private var documentOverflows: Bool {
        guard let documentView = scrollView.documentView else { return false }
        return documentView.frame.height > scrollView.contentView.bounds.height + 1
    }

    override func layout() {
        super.layout()
        // Measure against this layout's height, not the scroll view's old frame.
        scrollView.frame.size.height = bounds.height
        let visible = showsMinimap && documentOverflows
        let minimapWidth = visible ? MinimapMetrics.width : 0
        scrollView.frame = NSRect(x: 0, y: 0, width: bounds.width - minimapWidth, height: bounds.height)
        minimap.frame = NSRect(x: bounds.width - minimapWidth, y: 0, width: minimapWidth, height: bounds.height)
        minimap.isHidden = !visible
        minimap.needsDisplay = true
    }

    /// Called when the text or the scroll position changes.
    func contentChanged() {
        let wasVisible = !minimap.isHidden
        if wasVisible != (showsMinimap && documentOverflows) { needsLayout = true }
        minimap.needsDisplay = true
    }
}
