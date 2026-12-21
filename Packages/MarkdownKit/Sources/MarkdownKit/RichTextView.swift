import AppKit

/// A TextKit 1 text view that draws rich-mode decorations the text cannot
/// carry itself: a bar beside quotes and checkboxes over task markers. The
/// editor and the Finder preview both use it, so they look the same.
open class RichTextView: NSTextView {
    public var quoteBarColor: NSColor = .tertiaryLabelColor
    public var taskCheckboxColor: NSColor = .secondaryLabelColor

    override open func drawBackground(in rect: NSRect) {
        super.drawBackground(in: rect)
        drawQuoteBars(in: rect)
        drawTableRules(in: rect)
    }

    /// The rule under a table header, across the table's width.
    private func drawTableRules(in rect: NSRect) {
        guard let layoutManager, let textContainer, let storage = textStorage else { return }
        let glyphs = layoutManager.glyphRange(forBoundingRect: rect, in: textContainer)
        let characters = layoutManager.characterRange(forGlyphRange: glyphs, actualGlyphRange: nil)
        quoteBarColor.setFill()
        storage.enumerateAttribute(.markdownTableRule, in: characters) { value, range, _ in
            guard value != nil else { return }
            let glyph = layoutManager.glyphIndexForCharacter(at: range.location)
            let line = layoutManager.lineFragmentRect(forGlyphAt: glyph, effectiveRange: nil)
            let paragraph = storage.attribute(
                .paragraphStyle,
                at: range.location,
                effectiveRange: nil
            ) as? NSParagraphStyle
            let width = (paragraph?.tabStops.last?.location ?? 0) + RichDecoration.tableTrailing
            NSRect(
                x: textContainerOrigin.x + textContainer.lineFragmentPadding,
                y: textContainerOrigin.y + line.midY - 0.5,
                width: max(width, RichDecoration.tableTrailing * 4),
                height: 1
            ).fill()
        }
    }

    override open func draw(_ dirtyRect: NSRect) {
        super.draw(dirtyRect)
        forEachVisibleTask { rect, isChecked, _ in
            guard rect.intersects(dirtyRect) else { return }
            drawCheckbox(in: rect, isChecked: isChecked)
        }
    }

    /// Calls `body` with the frame, state and text range of every task
    /// marker on screen.
    public func forEachVisibleTask(_ body: (NSRect, Bool, NSRange) -> Void) {
        guard let layoutManager, let textContainer, let storage = textStorage else { return }
        let glyphs = layoutManager.glyphRange(forBoundingRect: visibleRect, in: textContainer)
        let characters = layoutManager.characterRange(forGlyphRange: glyphs, actualGlyphRange: nil)
        storage.enumerateAttribute(.markdownTask, in: characters) { value, range, _ in
            guard let isChecked = value as? Bool else { return }
            let markerGlyphs = layoutManager.glyphRange(forCharacterRange: range, actualCharacterRange: nil)
            var rect = layoutManager.boundingRect(forGlyphRange: markerGlyphs, in: textContainer)
            rect.origin.x += textContainerOrigin.x
            rect.origin.y += textContainerOrigin.y
            body(rect, isChecked, range)
        }
    }

    /// A rounded square, filled with a check mark when done, sized to the
    /// text and set at the marker's left edge ("[x]" is wider than "[ ]", so
    /// centring would make checked and unchecked boxes misalign).
    private func drawCheckbox(in markerRect: NSRect, isChecked: Bool) {
        let side = min(markerRect.height * RichDecoration.checkboxScale, markerRect.width)
        let box = NSRect(
            x: markerRect.minX + RichDecoration.checkboxLeading,
            y: markerRect.midY - side / 2 + RichDecoration.checkboxBaselineNudge,
            width: side,
            height: side
        ).integral.insetBy(dx: 0.5, dy: 0.5)
        let path = NSBezierPath(roundedRect: box, xRadius: side * 0.22, yRadius: side * 0.22)
        if isChecked {
            taskCheckboxColor.setFill()
            path.fill()
            let check = NSBezierPath()
            check.move(to: NSPoint(x: box.minX + side * 0.25, y: box.midY + side * 0.02))
            check.line(to: NSPoint(x: box.minX + side * 0.43, y: box.maxY - side * 0.27))
            check.line(to: NSPoint(x: box.maxX - side * 0.22, y: box.minY + side * 0.28))
            check.lineWidth = max(1.5, side * 0.12)
            check.lineCapStyle = .round
            check.lineJoinStyle = .round
            (backgroundColor.usingColorSpace(.sRGB) ?? .white).setStroke()
            check.stroke()
        } else {
            taskCheckboxColor.setStroke()
            path.lineWidth = RichDecoration.checkboxLineWidth
            path.stroke()
        }
    }

    private func drawQuoteBars(in rect: NSRect) {
        guard let layoutManager, let textContainer, let storage = textStorage else { return }
        let glyphs = layoutManager.glyphRange(forBoundingRect: rect, in: textContainer)
        let characters = layoutManager.characterRange(forGlyphRange: glyphs, actualGlyphRange: nil)
        quoteBarColor.setFill()
        storage.enumerateAttribute(.markdownQuote, in: characters) { value, range, _ in
            guard value != nil else { return }
            let quoteGlyphs = layoutManager.glyphRange(forCharacterRange: range, actualCharacterRange: nil)
            var bar = layoutManager.boundingRect(forGlyphRange: quoteGlyphs, in: textContainer)
            bar.origin.x = textContainerOrigin.x + RichDecoration.quoteBarInset
            bar.origin.y += textContainerOrigin.y
            bar.size.width = RichDecoration.quoteBarWidth
            NSBezierPath(roundedRect: bar, xRadius: 1.5, yRadius: 1.5).fill()
        }
    }
}

private enum RichDecoration {
    static let checkboxScale: CGFloat = 0.62
    static let checkboxLineWidth: CGFloat = 1.3
    static let checkboxLeading: CGFloat = 1
    /// Text sits slightly below the line fragment's middle.
    static let checkboxBaselineNudge: CGFloat = 0.5
    static let quoteBarInset: CGFloat = 4
    static let quoteBarWidth: CGFloat = 3
    /// How far the header rule runs past the last column's stop.
    static let tableTrailing: CGFloat = 60
}
