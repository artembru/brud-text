import AppKit
import MarkdownKit

/// The text view: plain text editing plus the current-line highlight,
/// auto-indent and the editor commands in `EditorCommand`.
final class EditorTextView: RichTextView {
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
    /// Moves the Markdown block at the caret; nil for other languages.
    var onMoveBlock: ((MoveDirection) -> Void)?
    var richModeState: () -> (available: Bool, isOn: Bool) = { (false, false) }
    /// The document's language decides Markdown commands and comments.
    var language: EditorLanguage = .plainText
    var closesBrackets = true
    /// Marks for spaces, tabs and line ends (source mode only).
    var showsInvisibles = false {
        didSet { needsDisplay = true }
    }

    var invisiblesColor: NSColor = .tertiaryLabelColor

    var wrapsLines = true {
        didSet { if wrapsLines != oldValue { applyWrapping() } }
    }

    /// Called when the view gets wider or narrower, so rich mode can re-centre its column.
    var onWidthChange: (() -> Void)?

    override func setFrameSize(_ newSize: NSSize) {
        let widthChanged = newSize.width != frame.width
        super.setFrameSize(newSize)
        if widthChanged { onWidthChange?() }
    }

    // MARK: Current line

    override func drawBackground(in rect: NSRect) {
        super.drawBackground(in: rect)
        // A look-only view (the Finder preview) has no current line.
        guard isEditable, let lineRect = currentLineRect(), lineRect.intersects(rect) else { return }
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
        multiCursor.selectionChanged()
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

    override func draw(_ dirtyRect: NSRect) {
        super.draw(dirtyRect)
        multiCursor.draw(
            in: dirtyRect,
            insertionColor: insertionPointColor,
            selectionColor: (selectedTextAttributes[.backgroundColor] as? NSColor) ?? .selectedTextBackgroundColor
        )
        drawImages(in: dirtyRect)
        drawInvisibles(in: dirtyRect)
        dragHandle?.draw()
    }

    weak var imageCache: ImageCache?
    /// Gets the files dragged over the text (`EditorTextView+FileDrop`).
    weak var fileDropDestination: NSDraggingDestination?
    private(set) lazy var multiCursor = MultiCursor(textView: self)

    // MARK: Multiple cursors

    /// Editing and movement keys while several cursors exist.
    private func handleMultiCursorCommand(_ selector: Selector) -> Bool {
        switch selector {
        case #selector(deleteBackward(_:)): multiCursor.deleteBackward()
        case #selector(deleteForward(_:)): multiCursor.deleteForward()
        case #selector(insertNewline(_:)): multiCursor.insert(lineEnding)
        case #selector(insertTab(_:)): multiCursor.insert("\t")
        case #selector(cancelOperation(_:)): multiCursor.clear()
        default: return multiCursor.move(selector)
        }
        return true
    }

    /// Set for Markdown documents; nil elsewhere.
    var slashMenu: SlashMenu?
    /// Set in rich mode only.
    var dragHandle: BlockDragHandle? {
        didSet { needsDisplay = true }
    }

    // MARK: Drag handle

    override func updateTrackingAreas() {
        super.updateTrackingAreas()
        for area in trackingAreas where area.owner === self && area.userInfo?["dragHandle"] != nil {
            removeTrackingArea(area)
        }
        addTrackingArea(NSTrackingArea(
            rect: .zero,
            options: [.mouseMoved, .mouseEnteredAndExited, .activeInKeyWindow, .inVisibleRect],
            owner: self,
            userInfo: ["dragHandle": true]
        ))
    }

    override func mouseMoved(with event: NSEvent) {
        super.mouseMoved(with: event)
        dragHandle?.pointerMoved(to: convert(event.locationInWindow, from: nil))
    }

    override func mouseExited(with event: NSEvent) {
        super.mouseExited(with: event)
        dragHandle?.pointerExited()
    }

    // MARK: Slash menu

    override func insertText(_ string: Any, replacementRange: NSRange) {
        if multiCursor.isActive, !hasMarkedText() {
            // Input methods compose at one place only; plain typing goes to every cursor.
            multiCursor.insert((string as? String) ?? (string as? NSAttributedString)?.string ?? "")
            return
        }
        if closesBrackets, !hasMarkedText(), let typed = string as? String,
           replacementRange.location == NSNotFound || replacementRange == selectedRange(),
           let pair = AutoPair.insert(typed, in: self.string as NSString, selection: selectedRange())
        {
            return apply(pair)
        }
        super.insertText(string, replacementRange: replacementRange)
        if (string as? String) == "/" || (string as? NSAttributedString)?.string == "/" {
            slashMenu?.slashTyped(at: selectedRange().location - 1)
        } else {
            slashMenu?.textOrSelectionChanged()
        }
    }

    override func doCommand(by selector: Selector) {
        if multiCursor.isActive, handleMultiCursorCommand(selector) { return }
        if slashMenu?.handle(selector) == true { return }
        super.doCommand(by: selector)
        slashMenu?.textOrSelectionChanged()
    }

    override func resignFirstResponder() -> Bool {
        slashMenu?.close()
        return super.resignFirstResponder()
    }

    /// A click on a checkbox toggles "[ ]" and "[x]" as an ordinary, undoable edit.
    override func mouseDown(with event: NSEvent) {
        guard isEditable else { return super.mouseDown(with: event) } // no checkbox clicks in a preview
        if dragHandle?.mouseDown(event) == true { return }
        if event.modifierFlags.contains(.option), !event.modifierFlags.contains(.command) {
            // Option-click adds a cursor (Option-drag keeps its rectangular selection).
            let location = characterIndexForInsertion(at: convert(event.locationInWindow, from: nil))
            multiCursor.add(NSRange(location: location, length: 0))
            return
        }
        let point = convert(event.locationInWindow, from: nil)
        var toggled = false
        forEachVisibleTask { rect, isChecked, range in
            guard !toggled, rect.asHitArea.contains(point) else { return }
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

    @objc func moveBlockUp(_: Any?) {
        onMoveBlock?(.up)
    }

    @objc func moveBlockDown(_: Any?) {
        onMoveBlock?(.down)
    }

    override func validateMenuItem(_ menuItem: NSMenuItem) -> Bool {
        switch menuItem.action {
        case EditorCommand.toggleSoftWrap:
            menuItem.state = wrapsLines ? .on : .off
            return true
        case EditorCommand.toggleLineNumbers:
            menuItem.state = lineNumbersVisible() ? .on : .off
            return !richModeState().isOn // rich mode has no gutter
        case EditorCommand.moveBlockUp, EditorCommand.moveBlockDown:
            return onMoveBlock != nil
        case let action? where EditorCommand.markdownOnly.contains(action):
            return isEditable && language == .markdown
        case EditorCommand.toggleComment:
            return isEditable && language.commentSyntax != nil
        case EditorCommand.toggleRichMode:
            let state = richModeState()
            menuItem.state = state.isOn ? .on : .off
            return state.available
        default:
            return super.validateMenuItem(menuItem)
        }
    }
}

private extension EditorTextView {
    func applyWrapping() {
        guard let textContainer, let scrollView = enclosingScrollView else { return }
        let unlimited = CGFloat.greatestFiniteMagnitude
        scrollView.hasHorizontalScroller = !wrapsLines
        isHorizontallyResizable = !wrapsLines
        textContainer.widthTracksTextView = wrapsLines
        if wrapsLines {
            // The line numbers cover the clip view's left inset, which the
            // scroll view's own content size leaves out.
            let clip = scrollView.contentView
            let width = clip.bounds.width - clip.contentInsets.left - clip.contentInsets.right
            textContainer.containerSize = NSSize(width: width - textContainerInset.width * 2, height: unlimited)
            setFrameSize(NSSize(width: width, height: frame.height))
        } else {
            textContainer.containerSize = NSSize(width: unlimited, height: unlimited)
        }
    }
}
