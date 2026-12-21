import AppKit
import MarkdownKit
import ThemeKit

/// `EditorEngine` backed by `NSTextView` on TextKit 1 with non-contiguous
/// layout, chosen in decision 0004 for large-file speed and marker hiding.
@MainActor
public final class TextViewEngine: NSObject, EditorEngine {
    private let scrollView = NSScrollView()
    private let textView = EditorTextView(usingTextLayoutManager: false)
    private(set) var lineIndex = LineIndex(text: "")
    /// Views can outlive the engine (a window may still hold them), so the
    /// callbacks below hold the engine weakly.
    private lazy var ruler = LineNumberRuler(scrollView: scrollView) { [weak self] in
        self?.lineIndex ?? LineIndex(text: "")
    }

    private var theme: Theme
    private var highlighter: SyntaxHighlighter?
    private var highlightScheduled = false
    private lazy var richMode = RichModeController(textView: textView)
    /// Hides marked characters and draws bullets; shared with the Quick Look preview.
    private let richLayout = RichLayoutDelegate()
    /// Whether line numbers were showing before rich mode hid them.
    private var rulersVisibleInSource = true

    public var onTextChange: (() -> Void)?

    public init(theme: Theme) {
        self.theme = theme
        super.init()
        configureTextView()
        configureScrollView()
        apply(theme)
    }

    public var view: NSView { scrollView }

    public var text: String {
        get { textView.string }
        set {
            textView.string = newValue
            // A newly loaded text starts at the top, not with the caret at its end.
            textView.setSelectedRange(NSRange(location: 0, length: 0))
        }
    }

    public var mode: EditorMode = .source {
        didSet {
            if mode == .rich, !isRichModeAvailable { mode = .source }
            if mode != oldValue { switchMode() }
        }
    }

    public var isRichModeAvailable: Bool { highlighter?.markdownTree != nil }

    public var language: EditorLanguage = .plainText {
        didSet {
            guard language != oldValue else { return }
            resetHighlighter()
        }
    }

    public var documentFolder: URL? {
        get { richMode.images.documentFolder }
        set { richMode.images.documentFolder = newValue }
    }

    public var lineEnding: String {
        get { textView.lineEnding }
        set { textView.lineEnding = newValue }
    }

    public var selectedRange: NSRange {
        get { textView.selectedRange() }
        set {
            textView.setSelectedRange(newValue)
            textView.scrollRangeToVisible(newValue)
        }
    }

    public func apply(_ theme: Theme) {
        self.theme = theme
        highlighter?.apply(theme)
        textView.slashMenu?.apply(theme)
        scheduleHighlight()
        textView.font = theme.editorFont
        textView.textColor = theme.textColor
        textView.backgroundColor = theme.backgroundColor
        textView.insertionPointColor = theme.insertionPointColor
        textView.typingAttributes = [.font: theme.editorFont, .foregroundColor: theme.textColor]
        textView.currentLineBackground = theme.currentLineBackground
        textView.taskCheckboxColor = theme.syntaxCodeColor
        textView.quoteBarColor = theme.syntaxMarkerColor
        ruler.numberColor = theme.lineNumberColor
        ruler.currentNumberColor = theme.currentLineNumberColor
        ruler.font = .monospacedDigitSystemFont(
            ofSize: theme.editorFont.pointSize * EditorLayout.gutterFontScale,
            weight: .regular
        )
        textView.needsDisplay = true
        ruler.needsDisplay = true
    }

    public func focus() {
        textView.window?.makeFirstResponder(textView)
    }

    private func configureTextView() {
        textView.delegate = self
        textView.textStorage?.delegate = self
        textView.isRichText = false
        textView.importsGraphics = false
        textView.allowsUndo = true
        textView.usesFindBar = true
        textView.isIncrementalSearchingEnabled = true
        // Plain files are the truth: never rewrite what the user typed.
        textView.isAutomaticQuoteSubstitutionEnabled = false
        textView.isAutomaticDashSubstitutionEnabled = false
        textView.isAutomaticTextReplacementEnabled = false
        textView.isAutomaticSpellingCorrectionEnabled = false
        textView.isContinuousSpellCheckingEnabled = false
        textView.textContainerInset = EditorLayout.textInset
        textView.isVerticallyResizable = true
        textView.isHorizontallyResizable = false
        textView.autoresizingMask = [.width]
        textView.minSize = .zero
        textView.maxSize = NSSize(width: CGFloat.greatestFiniteMagnitude, height: CGFloat.greatestFiniteMagnitude)
        textView.textContainer?.widthTracksTextView = true
        // Without this, an edit near the top of a 10 MB file re-lays out the
        // whole document (seconds per keystroke). See decision 0004.
        textView.layoutManager?.allowsNonContiguousLayout = true
        textView.onSelectionChange = { [weak self] in
            guard let self else { return }
            ruler.needsDisplay = true
            textView.slashMenu?.textOrSelectionChanged()
            if mode == .rich {
                richMode.selectionDidChange(theme: theme)
                scheduleHighlight() // markers show on the caret's line
            }
        }
        textView.onToggleRichMode = { [weak self] in
            guard let self else { return }
            mode = mode == .rich ? .source : .rich
        }
        textView.richModeState = { [weak self] in (self?.isRichModeAvailable ?? false, self?.mode == .rich) }
        textView.imageCache = richMode.images
        textView.layoutManager?.delegate = richLayout
        textView.onToggleLineNumbers = { [weak self] in self?.scrollView.rulersVisible.toggle() }
        textView.lineNumbersVisible = { [weak self] in self?.scrollView.rulersVisible ?? false }
    }

    private func configureScrollView() {
        scrollView.hasVerticalScroller = true
        scrollView.autohidesScrollers = true
        scrollView.borderType = .noBorder
        scrollView.documentView = textView
        scrollView.verticalRulerView = ruler
        scrollView.hasVerticalRuler = true
        scrollView.rulersVisible = true
        scrollView.contentView.postsBoundsChangedNotifications = true
        NotificationCenter.default.addObserver(
            self,
            selector: #selector(visibleTextChanged),
            name: NSView.boundsDidChangeNotification,
            object: scrollView.contentView
        )
    }

    @objc private func visibleTextChanged(_: Notification) {
        scheduleHighlight()
    }

    /// Keeps the line index and the syntax tree in step with every edit,
    /// including loading.
    func textStorageDidEdit(range: NSRange, changeInLength: Int) {
        // Start and old-end points come from the index before it moves.
        let start = position(at: range.location)
        let oldEnd = position(at: range.upperBound - changeInLength)
        lineIndex.update(editedRange: range, changeInLength: changeInLength, in: textView.string as NSString)
        richMode.textDidChange()
        ruler.updateThickness()
        ruler.needsDisplay = true

        guard highlighter != nil else { return }
        if (textView.string as NSString).length > EditorLayout.highlightingLimit {
            resetHighlighter()
            return
        }
        let edit = TextEdit(start: start, oldEnd: oldEnd, newEnd: position(at: range.upperBound))
        highlighter?.didEdit(edit, text: textView.string)
        scheduleHighlight()
    }

    private func position(at offset: Int) -> TextEdit.Position {
        let row = lineIndex.line(containing: offset)
        return TextEdit.Position(offset: offset, row: row, column: offset - lineIndex.lineStarts[row])
    }

    /// Builds a highlighter for the current language and text, or removes
    /// highlighting for plain text and very large files.
    private func resetHighlighter() {
        let wholeText = NSRange(location: 0, length: (textView.string as NSString).length)
        textView.layoutManager?.removeTemporaryAttribute(.foregroundColor, forCharacterRange: wholeText)
        highlighter = nil
        textView.slashMenu?.close()
        textView.slashMenu = language == .markdown ? SlashMenu(textView: textView, theme: theme) : nil
        textView.onMoveBlock = language == .markdown ? { [weak self] direction in self?.moveBlock(direction) } : nil
        if mode == .rich { mode = .source }
        guard language != .plainText, wholeText.length <= EditorLayout.highlightingLimit,
              let layoutManager = textView.layoutManager
        else { return }
        do {
            let highlighter = try SyntaxHighlighter(language: language, layoutManager: layoutManager, theme: theme)
            highlighter.load(textView.string)
            self.highlighter = highlighter
            scheduleHighlight()
        } catch {
            // The editor stays fully usable without colours.
            NSLog("Brud Text: highlighting unavailable for %@: %@", "\(language)", "\(error)")
        }
    }

    /// Highlights the visible text once the current edit or scroll is done;
    /// layout must not be queried while the text storage is mid-edit.
    private func scheduleHighlight() {
        guard highlighter != nil, !highlightScheduled else { return }
        highlightScheduled = true
        DispatchQueue.main.async { [weak self] in
            guard let self else { return }
            highlightScheduled = false
            highlightVisibleText()
        }
    }

    var isHighlighting: Bool { highlighter != nil }

    /// Tests run without a visible window, so they can style everything.
    func highlightVisibleTextForTesting(wholeDocument: Bool) {
        let all = NSRange(location: 0, length: (textView.string as NSString).length)
        guard wholeDocument, let highlighter else { return highlightVisibleText() }
        switch mode {
        case .source: highlighter.highlight(all, in: textView.string)
        case .rich:
            guard let markdown = highlighter.markdownTree else { return }
            richMode.style(all, tree: markdown, theme: theme)
        }
    }

    func styledCapturesForTesting() -> [String] {
        let all = NSRange(location: 0, length: (textView.string as NSString).length)
        return (highlighter?.styledCaptures(in: all, text: textView.string) ?? [])
            .map { "\($0.range.location)+\($0.range.length):\($0.style)" }
            .sorted()
    }

    func highlightVisibleText() {
        guard let highlighter, let characters = visibleLines() else { return }
        switch mode {
        case .source: highlighter.highlight(characters, in: textView.string)
        case .rich:
            guard let markdown = highlighter.markdownTree else { return }
            richMode.style(characters, tree: markdown, theme: theme)
            highlighter.highlightCodeFences(characters, in: textView.string)
        }
    }

    /// Swaps the block at the caret with its neighbour as one undoable edit,
    /// keeping the caret at the same place inside the moved block.
    private func moveBlock(_ direction: MoveDirection) {
        guard let tree = highlighter?.markdownTree else { return }
        let text = textView.string
        let caret = textView.selectedRange().location
        let blocks = tree.blocks(in: text)
        guard let move = BlockMover.move(blockAt: caret, direction, in: text, blocks: blocks),
              let block = blocks.last(where: { $0.location <= caret && caret <= NSMaxRange($0.range) }),
              textView.shouldChangeText(in: move.range, replacementString: move.replacement)
        else { return NSSound.beep() }
        textView.replaceCharacters(in: move.range, with: move.replacement)
        textView.didChangeText()
        let caretInBlock = caret - block.location
        textView.setSelectedRange(NSRange(location: move.movedBlockLocation + caretInBlock, length: 0))
        textView.scrollRangeToVisible(textView.selectedRange())
    }

    /// The visible text, widened to whole lines.
    private func visibleLines() -> NSRange? {
        guard let layoutManager = textView.layoutManager, let textContainer = textView.textContainer else {
            return nil
        }
        let glyphs = layoutManager.glyphRange(forBoundingRect: textView.visibleRect, in: textContainer)
        let characters = layoutManager.characterRange(forGlyphRange: glyphs, actualGlyphRange: nil)
        return (textView.string as NSString).lineRange(for: characters)
    }

    /// Switches drawing while keeping the caret and the first visible line in place.
    private func switchMode() {
        let anchor = visibleLines()?.location ?? 0
        switch mode {
        case .rich:
            rulersVisibleInSource = scrollView.rulersVisible
            scrollView.rulersVisible = false
            richMode.enter(theme: theme)
        case .source:
            richMode.leave(theme: theme)
            scrollView.rulersVisible = rulersVisibleInSource
        }
        highlightVisibleText()
        scrollToLine(at: anchor)
    }

    private func scrollToLine(at offset: Int) {
        guard let layoutManager = textView.layoutManager, offset < (textView.string as NSString).length else { return }
        let glyph = layoutManager.glyphIndexForCharacter(at: offset)
        let line = layoutManager.lineFragmentRect(forGlyphAt: glyph, effectiveRange: nil)
        textView.scroll(NSPoint(x: 0, y: line.minY + textView.textContainerOrigin.y - EditorLayout.textInset.height))
    }
}
