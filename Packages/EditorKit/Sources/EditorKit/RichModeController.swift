import AppKit
import MarkdownKit
import ThemeKit

/// Applies rich-mode styling to the visible text and keeps it current as the
/// text, the caret and the scroll position change.
@MainActor
final class RichModeController {
    private unowned let textView: EditorTextView
    let images = ImageCache()
    /// Bumped on every character edit, so restyling can tell nothing changed.
    private(set) var textVersion = 0
    /// What is already styled for the current text and caret line. Scrolling
    /// styles only lines not styled yet: restyling edits the text storage,
    /// which makes the layout manager lay the visible text out again.
    private var styled = IndexSet()
    private var styledVersion = -1
    private var styledRevealed = NSRange(location: NSNotFound, length: 0)
    /// Characters styled so far, for tests of the incremental styling.
    private(set) var styledCharacters = 0

    init(textView: EditorTextView) {
        self.textView = textView
    }

    func textDidChange() {
        textVersion += 1
    }

    /// Styles the parts of `range` not styled yet for this text and caret
    /// line; restyling identical text would relayout it for nothing and keep
    /// the app busy when idle.
    func style(_ range: NSRange, tree: MarkdownSyntaxTree, theme: Theme) {
        guard let storage = textView.textStorage else { return }
        let text = storage.string as NSString
        // A view for looking only has no line being edited: hide markers everywhere.
        let caret = textView.isEditable ? textView.selectedRange() : NSRange(location: NSNotFound, length: 0)
        let revealed = caret.location <= text.length ? text.lineRange(for: caret) : caret
        if styledVersion != textVersion {
            styled = IndexSet()
            styledVersion = textVersion
        } else if styledRevealed != revealed {
            // Only the old and new caret lines change which markers show.
            for line in [styledRevealed, revealed] where line.location != NSNotFound {
                styled.remove(integersIn: line.location ..< min(NSMaxRange(line), text.length))
            }
        }
        styledRevealed = revealed
        guard let wanted = Range(range) else { return }
        let missing = IndexSet(integersIn: wanted).subtracting(styled)
        let width = textView.textContainer?.size.width ?? textView.bounds.width
        for gap in missing.rangeView {
            let part = NSRange(gap)
            let captures = tree.captures(.richElements, in: part, text: storage.string)
            RichStyler
                .style(storage, range: part, captures: captures, theme: theme, revealed: caret) { [images] source in
                    images.image(for: source).map { images.displaySize(of: $0, fittingWidth: width - 10).height }
                }
        }
        styled.formUnion(missing)
        styledCharacters += missing.count
    }

    /// Forgets what is styled (theme change, entering or leaving rich mode).
    func invalidate() {
        styled = IndexSet()
        styledVersion = -1
    }

    func enter(theme: Theme) {
        invalidate()
        let all = NSRange(location: 0, length: textView.textStorage?.length ?? 0)
        // Source-mode colours are temporary attributes that would override
        // rich-mode colours.
        textView.layoutManager?.removeTemporaryAttribute(.foregroundColor, forCharacterRange: all)
        textView.typingAttributes = RichStyler.baseAttributes(theme)
    }

    func leave(theme: Theme) {
        invalidate()
        guard let storage = textView.textStorage else { return }
        RichStyler.clear(storage, range: NSRange(location: 0, length: storage.length), theme: theme)
        textView.typingAttributes = [.font: theme.editorFont, .foregroundColor: theme.textColor]
    }

    func selectionDidChange(theme: Theme) {
        textView.typingAttributes = RichStyler.baseAttributes(theme)
    }
}
