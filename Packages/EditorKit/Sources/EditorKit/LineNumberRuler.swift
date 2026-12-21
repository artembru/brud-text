import AppKit

/// The gutter: draws a number beside the first line fragment of every line
/// that is on screen, using the line index instead of counting newlines.
final class LineNumberRuler: NSRulerView {
    var numberColor: NSColor = .tertiaryLabelColor
    var currentNumberColor: NSColor = .labelColor
    var font: NSFont = .monospacedDigitSystemFont(ofSize: 11, weight: .regular) {
        didSet { updateThickness(force: true) }
    }

    private let lineIndex: () -> LineIndex
    private var digitCount = 0

    init(scrollView: NSScrollView, lineIndex: @escaping () -> LineIndex) {
        self.lineIndex = lineIndex
        super.init(scrollView: scrollView, orientation: .verticalRuler)
        clientView = scrollView.documentView
        // Since macOS 14 views do not clip by default; an unclipped ruler can
        // draw over the text.
        clipsToBounds = true
        updateThickness(force: true)
    }

    @available(*, unavailable)
    required init(coder _: NSCoder) {
        fatalError("init(coder:) is not used")
    }

    override func isAccessibilityElement() -> Bool {
        false
    }

    /// Widens the gutter only when the line count gains or loses a digit,
    /// because a thickness change re-lays out the text.
    func updateThickness(force: Bool = false) {
        let digits = max(GutterLayout.minimumDigits, String(lineIndex().lineCount).count)
        guard force || digits != digitCount else { return }
        digitCount = digits
        let digitWidth = ("8" as NSString).size(withAttributes: [.font: font]).width
        ruleThickness = ceil(CGFloat(digits) * digitWidth + GutterLayout.padding * 2)
    }

    override func drawHashMarksAndLabels(in _: NSRect) {
        guard let textView = clientView as? NSTextView,
              let layoutManager = textView.layoutManager,
              let textContainer = textView.textContainer
        else { return }
        let index = lineIndex()
        let text = textView.string as NSString
        let caretLine = index.line(containing: min(textView.selectedRange().location, text.length))
        let visibleGlyphs = layoutManager.glyphRange(forBoundingRect: textView.visibleRect, in: textContainer)

        layoutManager.enumerateLineFragments(forGlyphRange: visibleGlyphs) { fragment, _, _, glyphs, _ in
            let character = layoutManager.characterIndexForGlyph(at: glyphs.location)
            guard index.isLineStart(character) else { return } // a wrapped continuation
            let line = index.line(containing: character)
            self.drawNumber(line + 1, current: line == caretLine, fragment: fragment, in: textView)
        }
        // The empty line after a trailing break has no glyphs to enumerate.
        let extra = layoutManager.extraLineFragmentRect
        if !extra.isEmpty {
            let line = index.lineCount - 1
            drawNumber(line + 1, current: line == caretLine, fragment: extra, in: textView)
        }
    }

    private func drawNumber(_ number: Int, current: Bool, fragment: NSRect, in textView: NSTextView) {
        let attributes: [NSAttributedString.Key: Any] = [
            .font: font,
            .foregroundColor: current ? currentNumberColor : numberColor,
        ]
        let label = String(number) as NSString
        let size = label.size(withAttributes: attributes)
        let fragmentTop = convert(NSPoint(x: 0, y: fragment.minY + textView.textContainerOrigin.y), from: textView).y
        // Centre the number on the fragment so a smaller gutter font lines up.
        let origin = NSPoint(
            x: ruleThickness - GutterLayout.padding - size.width,
            y: fragmentTop + (fragment.height - size.height) / 2
        )
        label.draw(at: origin, withAttributes: attributes)
    }
}

private enum GutterLayout {
    static let minimumDigits = 3
    static let padding: CGFloat = 8
}
