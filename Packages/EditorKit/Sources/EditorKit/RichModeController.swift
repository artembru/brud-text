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
    private struct StyledPass: Equatable {
        let range: NSRange
        let version: Int
        let revealed: NSRange
    }

    private var lastStyled: StyledPass?

    init(textView: EditorTextView) {
        self.textView = textView
    }

    func textDidChange() {
        textVersion += 1
    }

    /// Styles `range` unless the same range, text and caret line were
    /// already styled; restyling identical text would relayout it for nothing
    /// and keep the app busy when idle.
    func style(_ range: NSRange, tree: MarkdownSyntaxTree, theme: Theme) {
        guard let storage = textView.textStorage else { return }
        let text = storage.string as NSString
        // A view for looking only has no line being edited: hide markers everywhere.
        let caret = textView.isEditable ? textView.selectedRange() : NSRange(location: NSNotFound, length: 0)
        let revealed = caret.location <= text.length ? text.lineRange(for: caret) : caret
        if let lastStyled, lastStyled.version == textVersion, lastStyled.revealed == revealed,
           NSIntersectionRange(lastStyled.range, range) == range
        {
            return
        }
        let captures = tree.captures(.richElements, in: range, text: storage.string)
        let width = textView.textContainer?.size.width ?? textView.bounds.width
        RichStyler.style(storage, range: range, captures: captures, theme: theme, revealed: caret) { [images] source in
            images.image(for: source).map { images.displaySize(of: $0, fittingWidth: width - 10).height }
        }
        lastStyled = StyledPass(range: range, version: textVersion, revealed: revealed)
    }

    func enter(theme: Theme) {
        lastStyled = nil
        let all = NSRange(location: 0, length: textView.textStorage?.length ?? 0)
        // Source-mode colours are temporary attributes that would override
        // rich-mode colours.
        textView.layoutManager?.removeTemporaryAttribute(.foregroundColor, forCharacterRange: all)
        textView.typingAttributes = RichStyler.baseAttributes(theme)
    }

    func leave(theme: Theme) {
        lastStyled = nil
        guard let storage = textView.textStorage else { return }
        RichStyler.clear(storage, range: NSRange(location: 0, length: storage.length), theme: theme)
        textView.typingAttributes = [.font: theme.editorFont, .foregroundColor: theme.textColor]
    }

    func selectionDidChange(theme: Theme) {
        textView.typingAttributes = RichStyler.baseAttributes(theme)
    }
}
