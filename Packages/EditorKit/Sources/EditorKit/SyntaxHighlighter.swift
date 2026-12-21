import AppKit
import MarkdownKit
import ThemeKit

/// Colours what is on screen from the document's syntax tree. Colours are
/// temporary layout attributes, so highlighting never enters the undo stack
/// or the file.
@MainActor
final class SyntaxHighlighter {
    private let tree: HighlightingTree
    /// The Markdown tree, which rich mode also uses; nil for other languages.
    let markdownTree: MarkdownSyntaxTree?
    private weak var layoutManager: NSLayoutManager?
    private var theme: Theme

    init(language: EditorLanguage, layoutManager: NSLayoutManager, theme: Theme) throws {
        switch language {
        case .plainText:
            throw HighlighterError.noGrammar(language)
        case .markdown:
            let markdown = try MarkdownSyntaxTree()
            markdownTree = markdown
            tree = markdown
        default:
            markdownTree = nil
            tree = try CodeSyntaxTree(language: language)
        }
        self.layoutManager = layoutManager
        self.theme = theme
    }

    enum HighlighterError: Error {
        case noGrammar(EditorLanguage)
    }

    func load(_ text: String) {
        tree.load(text)
    }

    func didEdit(_ edit: TextEdit, text: String) {
        tree.apply(edit, text: text)
    }

    func apply(_ theme: Theme) {
        self.theme = theme
    }

    /// The styled captures overlapping `range`, widest first.
    func styledCaptures(in range: NSRange, text: String) -> [(range: NSRange, style: SyntaxStyle)] {
        tree.highlightCaptures(in: range, text: text)
            .compactMap { capture in
                SyntaxStyle(captureName: capture.name)
                    .map { (NSRange(location: capture.location, length: capture.length), $0) }
            }
            .sorted { $0.range.length > $1.range.length }
    }

    /// Recolours `range`, normally the visible text.
    func highlight(_ range: NSRange, in text: String) {
        guard let layoutManager, range.length > 0 else { return }
        let captures = styledCaptures(in: range, text: text)
        layoutManager.removeTemporaryAttribute(.foregroundColor, forCharacterRange: range)
        // Wider captures first, so a delimiter inside a code block wins.
        for capture in captures {
            let clipped = NSIntersectionRange(capture.range, range)
            guard clipped.length > 0 else { continue }
            layoutManager.addTemporaryAttribute(
                .foregroundColor,
                value: capture.style.color(in: theme),
                forCharacterRange: clipped
            )
        }
    }
}
