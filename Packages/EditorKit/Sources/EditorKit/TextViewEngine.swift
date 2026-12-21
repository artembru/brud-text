import AppKit
import ThemeKit

/// `EditorEngine` backed by `NSTextView` on TextKit 1, the default named in
/// decision 0003 until the TextKit spike (C1) says otherwise.
@MainActor
public final class TextViewEngine: NSObject, EditorEngine {
    private let scrollView = NSScrollView()
    private let textView = NSTextView(usingTextLayoutManager: false)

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
    }

    public func focus() {
        textView.window?.makeFirstResponder(textView)
    }

    private func configureTextView() {
        textView.delegate = self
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
    }

    private func configureScrollView() {
        scrollView.hasVerticalScroller = true
        scrollView.autohidesScrollers = true
        scrollView.borderType = .noBorder
        scrollView.documentView = textView
    }
}

extension TextViewEngine: NSTextViewDelegate {
    public func textDidChange(_: Notification) {
        onTextChange?()
    }
}
