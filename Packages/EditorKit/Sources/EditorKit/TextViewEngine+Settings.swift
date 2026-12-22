import AppKit

/// The engine's display settings (Settings window, Finder preview).
public extension TextViewEngine {
    var isHighlighting: Bool { highlighter != nil }

    var showsMinimap: Bool {
        get { container.showsMinimap }
        set { container.showsMinimap = newValue }
    }

    /// False makes a view for looking only (the Finder preview): no caret,
    /// no selection, no drag handles or checkbox clicks, and rich mode
    /// hides markers on every line.
    var isEditable: Bool {
        get { textView.isEditable }
        set {
            textView.isEditable = newValue
            textView.isSelectable = newValue
            typingAids.apply()
            updateDragHandle()
            highlightVisibleText()
        }
    }

    var documentFolder: URL? {
        get { richMode.images.documentFolder }
        set { richMode.images.documentFolder = newValue }
    }

    var showsLineNumbers: Bool {
        get { mode == .rich ? rulersVisibleInSource : scrollView.rulersVisible }
        set {
            rulersVisibleInSource = newValue
            if mode == .source { scrollView.rulersVisible = newValue }
        }
    }

    var wrapsLines: Bool {
        get { textView.wrapsLines }
        set { textView.wrapsLines = newValue }
    }

    var indentUnit: String {
        get { textView.indentUnit }
        set { textView.indentUnit = newValue }
    }

    var lineEnding: String {
        get { textView.lineEnding }
        set { textView.lineEnding = newValue }
    }

    var typingOptions: TypingOptions {
        get { typingAids.options }
        set { typingAids.options = newValue }
    }

    var showsInvisibles: Bool {
        get { textView.showsInvisibles }
        set { textView.showsInvisibles = newValue }
    }

    var textLength: Int { textView.textStorage?.length ?? 0 }

    var lineCount: Int { lineIndex.lineCount }

    /// Puts the caret at the start of a 1-based line and shows it.
    func goToLine(_ line: Int) {
        let index = min(max(1, line), lineIndex.lineCount) - 1
        selectedRange = NSRange(location: lineIndex.lineStarts[index], length: 0)
        focus()
    }

    /// The 1-based line and column of a UTF-16 offset (the status bar).
    func lineAndColumn(at offset: Int) -> (line: Int, column: Int) {
        let clamped = min(max(0, offset), (textView.string as NSString).length)
        let line = lineIndex.line(containing: clamped)
        return (line + 1, clamped - lineIndex.lineStarts[line] + 1)
    }
}
