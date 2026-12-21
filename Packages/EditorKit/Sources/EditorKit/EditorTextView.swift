import AppKit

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
