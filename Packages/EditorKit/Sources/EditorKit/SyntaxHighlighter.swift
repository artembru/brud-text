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
    /// One parser per language used in code fences, made on first use.
    private var fenceParsers: [EditorLanguage: SnippetHighlighting] = [:]
    private var awaitedGrammars: Set<EditorLanguage> = []
    /// Called when a fence language finished compiling in the background,
    /// so the visible text can be coloured again.
    var onGrammarReady: (() -> Void)?

    init(language: EditorLanguage, layoutManager: NSLayoutManager, theme: Theme) throws {
        switch language {
        case .plainText:
            throw HighlighterError.noGrammar(language)
        case .markdown:
            let markdown = try MarkdownSyntaxTree()
            markdownTree = markdown
            tree = markdown
        case .latex:
            markdownTree = nil
            tree = LatexSyntaxTree()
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

    /// The styled captures overlapping `range`, widest first; code fences
    /// in Markdown add their own language's captures.
    func styledCaptures(in range: NSRange, text: String) -> [(range: NSRange, style: SyntaxStyle)] {
        (tree.highlightCaptures(in: range, text: text) + fenceCaptures(in: range, text: text))
            .compactMap { capture in
                SyntaxStyle(captureName: capture.name)
                    .map { (NSRange(location: capture.location, length: capture.length), $0) }
            }
            .sorted { $0.range.length > $1.range.length }
    }

    /// Captures from the code inside Markdown fences that name a language.
    private func fenceCaptures(in range: NSRange, text: String) -> [SyntaxCapture] {
        guard let markdownTree else { return [] }
        return markdownTree.codeFences(in: range, text: text).flatMap { fence -> [SyntaxCapture] in
            guard let language = EditorLanguage(fenceName: fence.language), language != .markdown,
                  let parser = fenceParser(for: language)
            else { return [] }
            return parser.captures(
                ofSnippet: NSRange(location: fence.contentLocation, length: fence.contentLength),
                text: text
            )
        }
    }

    private func fenceParser(for language: EditorLanguage) -> SnippetHighlighting? {
        if let parser = fenceParsers[language] { return parser }
        if language == .latex { // no grammar to compile (decision 0008)
            let parser = LatexSyntaxTree()
            fenceParsers[language] = parser
            return parser
        }
        guard !CodeGrammar.hasFailed(language) else { return nil }
        guard CodeGrammar.isReady(language) else {
            if awaitedGrammars.insert(language).inserted {
                let compiling = CodeGrammar.prepare(language)
                Task { [weak self] in
                    await compiling.value
                    self?.awaitedGrammars.remove(language)
                    self?.onGrammarReady?()
                }
            }
            return nil
        }
        let parser = try? CodeSyntaxTree(language: language)
        fenceParsers[language] = parser
        return parser
    }

    /// Rich mode styles Markdown itself; this colours only the code inside
    /// fences, as temporary attributes over the rich styling.
    func highlightCodeFences(_ range: NSRange, in text: String) {
        guard let layoutManager, range.length > 0 else { return }
        layoutManager.removeTemporaryAttribute(.foregroundColor, forCharacterRange: range)
        for capture in fenceCaptures(in: range, text: text) {
            guard let style = SyntaxStyle(captureName: capture.name) else { continue }
            let clipped = NSIntersectionRange(NSRange(location: capture.location, length: capture.length), range)
            guard clipped.length > 0 else { continue }
            layoutManager.addTemporaryAttribute(
                .foregroundColor,
                value: style.color(in: theme),
                forCharacterRange: clipped
            )
        }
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
