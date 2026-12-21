import AppKit
import MarkdownKit

/// The text view: plain text editing plus the current-line highlight,
/// auto-indent and the editor commands in `EditorCommand`.
final class EditorTextView: NSTextView {
    var currentLineBackground: NSColor = .clear
    /// Inserted by Shift Right; a tab until indentation settings arrive.
    var indentUnit = "\t"
    /// Inserted by Return, so new lines match the file's own line breaks.
    var lineEnding = "\n"
    /// Called after the selection moves, so the gutter can mark the current line.
    var onSelectionChange: (() -> Void)?
    var onToggleLineNumbers: (() -> Void)?
    var lineNumbersVisible: () -> Bool = { false }
    var onToggleRichMode: (() -> Void)?
    var richModeState: () -> (available: Bool, isOn: Bool) = { (false, false) }

    var wrapsLines = true {
        didSet { applyWrapping() }
    }

    // MARK: Current line

    override func drawBackground(in rect: NSRect) {
        super.drawBackground(in: rect)
        drawQuoteBars(in: rect)
        guard let lineRect = currentLineRect(), lineRect.intersects(rect) else { return }
        currentLineBackground.setFill()
        lineRect.fill()
    }

    override func setSelectedRanges(
        _ ranges: [NSValue],
        affinity: NSSelectionAffinity,
        stillSelecting: Bool
    ) {
        let before = currentLineRect()
        super.setSelectedRanges(ranges, affinity: affinity, stillSelecting: stillSelecting)
        if let before { setNeedsDisplay(before) }
        if let after = currentLineRect() { setNeedsDisplay(after) }
        onSelectionChange?()
    }

    /// The full-width rectangle of the logical line holding the insertion
    /// point, or nil while a range is selected.
    private func currentLineRect() -> NSRect? {
        guard let layoutManager, let textContainer, selectedRange().length == 0 else { return nil }
        let text = string as NSString
        let location = selectedRange().location
        var lineRect: NSRect
        if location == text.length, !layoutManager.extraLineFragmentRect.isEmpty {
            lineRect = layoutManager.extraLineFragmentRect
        } else {
            let lineRange = text.lineRange(for: NSRange(location: min(location, text.length), length: 0))
            let glyphs = layoutManager.glyphRange(forCharacterRange: lineRange, actualCharacterRange: nil)
            guard glyphs.length > 0 else { return nil }
            lineRect = layoutManager.boundingRect(forGlyphRange: glyphs, in: textContainer)
        }
        lineRect.origin.x = 0
        lineRect.size.width = bounds.width
        lineRect.origin.y += textContainerOrigin.y
        return lineRect
    }

    var quoteBarColor: NSColor = .tertiaryLabelColor

    /// A thin bar beside every line of a block quote in rich mode.
    private func drawQuoteBars(in rect: NSRect) {
        guard let layoutManager, let textContainer, let storage = textStorage else { return }
        let glyphs = layoutManager.glyphRange(forBoundingRect: rect, in: textContainer)
        let characters = layoutManager.characterRange(forGlyphRange: glyphs, actualGlyphRange: nil)
        quoteBarColor.setFill()
        storage.enumerateAttribute(.markdownQuote, in: characters) { value, range, _ in
            guard value != nil else { return }
            let quoteGlyphs = layoutManager.glyphRange(forCharacterRange: range, actualCharacterRange: nil)
            var bar = layoutManager.boundingRect(forGlyphRange: quoteGlyphs, in: textContainer)
            bar.origin.x = textContainerOrigin.x + EditorLayout.quoteBarInset
            bar.origin.y += textContainerOrigin.y
            bar.size.width = EditorLayout.quoteBarWidth
            bar.fill()
        }
    }

    /// Draws each image in the space its line reserved below itself.
    private func drawImages(in dirtyRect: NSRect) {
        guard let layoutManager, let textContainer, let storage = textStorage, let imageCache else { return }
        let glyphs = layoutManager.glyphRange(forBoundingRect: visibleRect, in: textContainer)
        let characters = layoutManager.characterRange(forGlyphRange: glyphs, actualGlyphRange: nil)
        storage.enumerateAttribute(.markdownImage, in: characters) { value, range, _ in
            guard let source = value as? String, let image = imageCache.image(for: source) else { return }
            let lastGlyph = layoutManager.glyphIndexForCharacter(at: max(range.location, NSMaxRange(range) - 1))
            let line = layoutManager.lineFragmentUsedRect(forGlyphAt: lastGlyph, effectiveRange: nil)
            let size = imageCache.displaySize(of: image, fittingWidth: textContainer.size.width - 10)
            let frame = NSRect(
                x: textContainerOrigin.x + textContainer.lineFragmentPadding,
                y: textContainerOrigin.y + line.maxY + EditorLayout.imageGap,
                width: size.width,
                height: size.height
            )
            if frame.intersects(dirtyRect) { image.draw(in: frame, from: .zero, operation: .sourceOver, fraction: 1) }
        }
    }

    // MARK: Task checkboxes

    /// Draws a checkbox over each task marker on screen; the marker's own
    /// characters are clear, so the checkbox replaces them visually.
    override func draw(_ dirtyRect: NSRect) {
        super.draw(dirtyRect)
        drawImages(in: dirtyRect)
        forEachVisibleTask { rect, isChecked in
            guard rect.intersects(dirtyRect) else { return }
            let symbol = isChecked ? "checkmark.square" : "square"
            let configuration = NSImage.SymbolConfiguration(pointSize: rect.height * 0.8, weight: .regular)
                .applying(.init(paletteColors: [taskCheckboxColor]))
            guard let image = NSImage(systemSymbolName: symbol, accessibilityDescription: nil)?
                .withSymbolConfiguration(configuration)
            else { return }
            let origin = NSPoint(x: rect.midX - image.size.width / 2, y: rect.midY - image.size.height / 2)
            image.draw(in: NSRect(origin: origin, size: image.size))
        }
    }

    var taskCheckboxColor: NSColor = .secondaryLabelColor
    weak var imageCache: ImageCache?

    /// A click on a checkbox toggles "[ ]" and "[x]" as an ordinary, undoable edit.
    override func mouseDown(with event: NSEvent) {
        let point = convert(event.locationInWindow, from: nil)
        var toggled = false
        forEachVisibleTask { rect, isChecked, range in
            guard !toggled, rect.insetBy(dx: -2, dy: -2).contains(point) else { return }
            toggled = true
            toggleTask(range: range, isChecked: isChecked)
        }
        if !toggled { super.mouseDown(with: event) }
    }

    func toggleTask(range: NSRange, isChecked: Bool) {
        let replacement = isChecked ? "[ ]" : "[x]"
        guard shouldChangeText(in: range, replacementString: replacement) else { return }
        replaceCharacters(in: range, with: replacement)
        didChangeText()
    }

    private func forEachVisibleTask(_ body: (NSRect, Bool) -> Void) {
        forEachVisibleTask { rect, isChecked, _ in body(rect, isChecked) }
    }

    private func forEachVisibleTask(_ body: (NSRect, Bool, NSRange) -> Void) {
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

    // MARK: Indentation

    /// A new line starts with the same spaces and tabs as the line it breaks.
    override func insertNewline(_: Any?) {
        let text = string as NSString
        let caret = selectedRange().location
        let lineStart = text.lineRange(for: NSRange(location: caret, length: 0)).location
        let beforeCaret = text.substring(with: NSRange(location: lineStart, length: caret - lineStart))
        insertText(lineEnding + Indentation.leadingWhitespace(of: beforeCaret), replacementRange: selectedRange())
    }

    @objc func shiftRight(_: Any?) {
        transformSelectedLines { Indentation.shiftRight($0, unit: self.indentUnit) }
    }

    @objc func shiftLeft(_: Any?) {
        transformSelectedLines(Indentation.shiftLeft)
    }

    /// Replaces the whole lines under the selection in one undoable edit and
    /// selects the result.
    private func transformSelectedLines(_ transform: (String) -> String) {
        let text = string as NSString
        let lines = text.lineRange(for: selectedRange())
        let replacement = transform(text.substring(with: lines))
        guard shouldChangeText(in: lines, replacementString: replacement) else { return }
        replaceCharacters(in: lines, with: replacement)
        didChangeText()
        setSelectedRange(NSRange(location: lines.location, length: (replacement as NSString).length))
    }

    // MARK: View commands

    @objc func toggleSoftWrap(_: Any?) {
        wrapsLines.toggle()
    }

    @objc func toggleLineNumbers(_: Any?) {
        onToggleLineNumbers?()
    }

    @objc func toggleRichMode(_: Any?) {
        onToggleRichMode?()
    }

    override func validateMenuItem(_ menuItem: NSMenuItem) -> Bool {
        switch menuItem.action {
        case EditorCommand.toggleSoftWrap:
            menuItem.state = wrapsLines ? .on : .off
            return true
        case EditorCommand.toggleLineNumbers:
            menuItem.state = lineNumbersVisible() ? .on : .off
            return !richModeState().isOn // rich mode has no gutter
        case EditorCommand.toggleRichMode:
            let state = richModeState()
            menuItem.state = state.isOn ? .on : .off
            return state.available
        default:
            return super.validateMenuItem(menuItem)
        }
    }

    private func applyWrapping() {
        guard let textContainer, let scrollView = enclosingScrollView else { return }
        let unlimited = CGFloat.greatestFiniteMagnitude
        scrollView.hasHorizontalScroller = !wrapsLines
        isHorizontallyResizable = !wrapsLines
        textContainer.widthTracksTextView = wrapsLines
        if wrapsLines {
            textContainer.containerSize = NSSize(width: scrollView.contentSize.width, height: unlimited)
            setFrameSize(NSSize(width: scrollView.contentSize.width, height: frame.height))
        } else {
            textContainer.containerSize = NSSize(width: unlimited, height: unlimited)
        }
    }
}
