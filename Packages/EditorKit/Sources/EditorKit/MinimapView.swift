import AppKit

/// A narrow overview of the document beside the text: the text itself in a
/// tiny monospaced font with its highlight colours, the visible part marked.
/// Clicking or dragging scrolls there. Only the lines in the minimap's own
/// height are drawn, so a 10 MB file costs no more than a short one.
@MainActor
final class MinimapView: NSView {
    weak var textView: NSTextView?
    var lineIndex: () -> LineIndex = { LineIndex(text: "") }
    var textColor: NSColor = .secondaryLabelColor
    var viewportColor: NSColor = .labelColor.withAlphaComponent(0.08)
    /// Highlight colours for a range of the text (empty for plain text).
    var colors: (NSRange) -> [(range: NSRange, color: NSColor)] = { _ in [] }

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

    /// Rendered 128-line chunks, reused while scrolling; cleared when the
    /// text, the theme or the width changes.
    private var chunks: [Int: NSImage] = [:]
    private var chunkWidth: CGFloat = 0
    private var pendingRefresh = false

    /// The text changed: redraw a moment later, so typing never waits on the minimap.
    func textChanged() {
        guard !pendingRefresh else { return }
        pendingRefresh = true
        DispatchQueue.main.asyncAfter(deadline: .now() + MinimapMetrics.refreshDelay) { [weak self] in
            guard let self else { return }
            pendingRefresh = false
            invalidate()
        }
    }

    /// Drops every rendered chunk (theme change, resize, text change).
    func invalidate() {
        chunks.removeAll()
        needsDisplay = true
    }

    override func draw(_: NSRect) {
        guard textView != nil, let visible = visibleLines() else { return }
        if chunkWidth != bounds.width { chunks.removeAll(); chunkWidth = bounds.width }
        let index = lineIndex()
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

        guard first < last else { return }
        let size = MinimapMetrics.chunkLines
        for chunk in (first / size) ... ((last - 1) / size) {
            let image = chunks[chunk] ?? render(chunk: chunk, index: index)
            chunks[chunk] = image
            let top = CGFloat(chunk * size - first) * MinimapMetrics.lineHeight
            image.draw(
                in: NSRect(x: 0, y: top, width: image.size.width, height: image.size.height),
                from: .zero,
                operation: .sourceOver,
                fraction: 1,
                respectFlipped: true,
                hints: nil
            )
        }
    }

    /// Draws one chunk of lines: the text in a tiny font with its highlight colours.
    private func render(chunk: Int, index: LineIndex) -> NSImage {
        let size = MinimapMetrics.chunkLines
        let image = NSImage(size: NSSize(
            width: max(1, bounds.width),
            height: CGFloat(size) * MinimapMetrics.lineHeight
        ))
        guard let textView else { return image }
        let text = textView.string as NSString
        let firstLine = chunk * size
        let lastLine = min(index.lineCount, firstLine + size)
        guard firstLine < lastLine else { return image }
        let start = index.lineStarts[firstLine]
        let end = lastLine < index.lineCount ? index.lineStarts[lastLine] : text.length
        let highlights = colors(NSRange(location: start, length: end - start))
        let font = NSFont.monospacedSystemFont(ofSize: MinimapMetrics.fontSize, weight: .semibold)
        image.lockFocusFlipped(true)
        for line in firstLine ..< lastLine {
            let lineStart = index.lineStarts[line]
            let lineEnd = line + 1 < index.lineCount ? index.lineStarts[line + 1] : text.length
            let lineRange = NSRange(location: lineStart, length: min(lineEnd - lineStart, MinimapMetrics.maxColumns))
            let rendered = NSMutableAttributedString(
                string: text.substring(with: lineRange).replacingOccurrences(of: "\t", with: "    "),
                attributes: [.font: font, .foregroundColor: textColor]
            )
            // Tabs widen the string, so colours apply only to tab-free lines.
            if rendered.length == lineRange.length {
                for highlight in highlights {
                    let overlap = NSIntersectionRange(highlight.range, lineRange)
                    guard overlap.length > 0 else { continue }
                    rendered.addAttribute(
                        .foregroundColor,
                        value: highlight.color,
                        range: NSRange(location: overlap.location - lineStart, length: overlap.length)
                    )
                }
            }
            rendered.draw(at: NSPoint(
                x: MinimapMetrics.inset,
                y: CGFloat(line - firstLine) * MinimapMetrics.lineHeight
            ))
        }
        image.unlockFocus()
        return image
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
    static let fontSize: CGFloat = 2.6
    static let chunkLines = 128
    /// How long after typing the minimap catches up.
    static let refreshDelay: TimeInterval = 0.3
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

    /// Rich mode is for reading prose; the minimap is for navigating code.
    var isRichMode = false {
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
        let visible = showsMinimap && !isRichMode && documentOverflows
        let minimapWidth = visible ? MinimapMetrics.width : 0
        scrollView.frame = NSRect(x: 0, y: 0, width: bounds.width - minimapWidth, height: bounds.height)
        minimap.frame = NSRect(x: bounds.width - minimapWidth, y: 0, width: minimapWidth, height: bounds.height)
        minimap.isHidden = !visible
        minimap.invalidate()
    }

    /// The scroll position changed: only the viewport mark moves.
    func scrolled() {
        updateVisibility()
        minimap.needsDisplay = true
    }

    /// The text changed: the minimap redraws shortly after.
    func textChanged() {
        updateVisibility()
        minimap.textChanged()
    }

    private func updateVisibility() {
        let wasVisible = !minimap.isHidden
        if wasVisible != (showsMinimap && !isRichMode && documentOverflows) { needsLayout = true }
    }
}
