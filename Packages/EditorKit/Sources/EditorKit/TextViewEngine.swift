import AppKit
import ThemeKit

/// `EditorEngine` backed by `NSTextView` on TextKit 1 with non-contiguous
/// layout, chosen in decision 0004 for large-file speed and marker hiding.
@MainActor
public final class TextViewEngine: NSObject, EditorEngine {
    private let scrollView = NSScrollView()
    private let textView = EditorTextView(usingTextLayoutManager: false)
    private(set) var lineIndex = LineIndex(text: "")
    private lazy var ruler = LineNumberRuler(scrollView: scrollView) { [unowned self] in lineIndex }

    public var onTextChange: (() -> Void)?

    public init(theme: Theme) {
        super.init()
        configureTextView()
        configureScrollView()
        apply(theme)
    }

    public var view: NSView { scrollView }

    public var text: String {
        get { textView.string }
        set { textView.string = newValue }
    }

    public var selectedRange: NSRange {
        get { textView.selectedRange() }
        set {
            textView.setSelectedRange(newValue)
            textView.scrollRangeToVisible(newValue)
        }
    }

    public func apply(_ theme: Theme) {
        textView.font = theme.editorFont
        textView.textColor = theme.textColor
        textView.backgroundColor = theme.backgroundColor
        textView.insertionPointColor = theme.insertionPointColor
        textView.typingAttributes = [.font: theme.editorFont, .foregroundColor: theme.textColor]
        textView.currentLineBackground = theme.currentLineBackground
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
        textView.onSelectionChange = { [unowned self] in ruler.needsDisplay = true }
        textView.onToggleLineNumbers = { [unowned self] in scrollView.rulersVisible.toggle() }
        textView.lineNumbersVisible = { [unowned self] in scrollView.rulersVisible }
    }

    private func configureScrollView() {
        scrollView.hasVerticalScroller = true
        scrollView.autohidesScrollers = true
        scrollView.borderType = .noBorder
        scrollView.documentView = textView
        scrollView.verticalRulerView = ruler
        scrollView.hasVerticalRuler = true
        scrollView.rulersVisible = true
    }

    /// Keeps the line index in step with every edit, including loading.
    private func textStorageDidEdit(range: NSRange, changeInLength: Int) {
        lineIndex.update(editedRange: range, changeInLength: changeInLength, in: textView.string as NSString)
        ruler.updateThickness()
        ruler.needsDisplay = true
    }
}

extension TextViewEngine: NSTextViewDelegate {
    public func textDidChange(_: Notification) {
        onTextChange?()
    }
}

extension TextViewEngine: NSTextStorageDelegate {
    public nonisolated func textStorage(
        _: NSTextStorage,
        didProcessEditing editedMask: NSTextStorageEditActions,
        range editedRange: NSRange,
        changeInLength delta: Int
    ) {
        guard editedMask.contains(.editedCharacters) else { return }
        // Text storage edits come from the text view, on the main thread.
        MainActor.assumeIsolated {
            textStorageDidEdit(range: editedRange, changeInLength: delta)
        }
    }
}
