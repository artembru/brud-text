import AppKit
import ThemeKit

/// Rich rendering of a whole Markdown text for read-only display, such as the
/// Finder preview. Needs no editor: show the result in a `RichTextView` (it
/// draws the checkboxes and quote bars) whose layout manager delegate is a
/// `RichLayoutDelegate`.
@MainActor
public enum MarkdownPreview {
    /// Longer texts are cut here so previews stay fast and small.
    public static let characterLimit = 200_000

    public struct Rendering {
        public let text: NSAttributedString
        public let isTruncated: Bool
    }

    public static func render(_ markdown: String, theme: Theme) throws -> Rendering {
        let full = markdown as NSString
        let isTruncated = full.length > characterLimit
        let text = isTruncated
            ? full.substring(with: full.rangeOfComposedCharacterSequences(for: NSRange(
                location: 0,
                length: characterLimit
            )))
            : markdown
        let storage = NSTextStorage(string: text)
        let tree = try MarkdownSyntaxTree()
        tree.load(text)
        let all = NSRange(location: 0, length: storage.length)
        RichStyler.style(
            storage,
            range: all,
            captures: tree.captures(.richElements, in: all, text: text),
            theme: theme,
            revealed: NSRange(location: NSNotFound, length: 0)
        )
        return Rendering(text: storage, isTruncated: isTruncated)
    }
}
