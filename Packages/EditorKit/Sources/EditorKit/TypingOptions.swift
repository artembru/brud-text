import AppKit

/// What the text view may do to what is typed. Everything that rewrites text
/// is off by default: plain files are the truth.
public struct TypingOptions: Equatable, Sendable {
    public var smartQuotes = false
    public var smartDashes = false
    public var textReplacement = false
    /// Spelling is checked in prose (Markdown and plain text), never in code.
    public var checksSpelling = true
    public var checksGrammar = false
    /// Typing an opening bracket or quote adds its closer.
    public var closesBrackets = true

    public init(
        smartQuotes: Bool = false,
        smartDashes: Bool = false,
        textReplacement: Bool = false,
        checksSpelling: Bool = true,
        checksGrammar: Bool = false,
        closesBrackets: Bool = true
    ) {
        self.smartQuotes = smartQuotes
        self.smartDashes = smartDashes
        self.textReplacement = textReplacement
        self.checksSpelling = checksSpelling
        self.checksGrammar = checksGrammar
        self.closesBrackets = closesBrackets
    }
}

/// Applies `TypingOptions` to a text view, with spelling only for prose.
@MainActor
final class TypingAids {
    private unowned let textView: NSTextView
    var options = TypingOptions() {
        didSet { apply() }
    }

    /// Decides spelling (prose only) and the commands the text view offers.
    var language: EditorLanguage = .plainText {
        didSet { apply() }
    }

    /// Markdown and plain text are prose; code languages are not.
    private var isProse: Bool { language == .markdown || language == .plainText }

    /// Whether spelling is asked for; outside an app (unit tests) the text
    /// view itself refuses to check spelling.
    private(set) var checksSpelling = false

    init(textView: NSTextView) {
        self.textView = textView
        apply()
    }

    /// Re-reads the text view's state (it became editable or read-only).
    func apply() {
        textView.isAutomaticQuoteSubstitutionEnabled = options.smartQuotes
        textView.isAutomaticDashSubstitutionEnabled = options.smartDashes
        textView.isAutomaticTextReplacementEnabled = options.textReplacement
        // Autocorrect rewrites words silently; it stays off.
        textView.isAutomaticSpellingCorrectionEnabled = false
        let spelling = options.checksSpelling && isProse && textView.isEditable
        checksSpelling = spelling
        textView.isContinuousSpellCheckingEnabled = spelling
        textView.isGrammarCheckingEnabled = spelling && options.checksGrammar
        if let editor = textView as? EditorTextView {
            editor.closesBrackets = options.closesBrackets
            editor.language = language
        }
    }
}
