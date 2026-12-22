import AppKit
import MarkdownKit
import ThemeKit

/// Colours what is on screen from the document's syntax tree. Colours are
/// temporary layout attributes, so highlighting never enters the undo stack
/// or the file.
@MainActor
final class SyntaxHighlighter {
    typealias StyledRange = (range: NSRange, style: SyntaxStyle)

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
    func styledCaptures(in range: NSRange, text: String) -> [StyledRange] {
        let captures = tree.highlightCaptures(in: range, text: text)
        guard markdownTree != nil else { return Self.resolved(captures, style: SyntaxStyle.init(codeCapture:)) }
        return Self.resolved(captures, style: SyntaxStyle.init(markdownCapture:))
            + fenceCaptures(in: range, text: text)
    }

    /// One style for each range, widest first. A grammar can name the same
    /// characters several times; its captures come least specific first, so
    /// the last one with a style wins.
    private static func resolved(
        _ captures: [SyntaxCapture],
        style: (String) -> SyntaxStyle?
    ) -> [StyledRange] {
        var styles: [NSRange: SyntaxStyle] = [:]
        for capture in captures {
            guard let style = style(capture.name) else { continue }
            styles[NSRange(location: capture.location, length: capture.length)] = style
        }
        return styles.map { (range: $0.key, style: $0.value) }
            .sorted { ($1.range.length, $0.range.location) < ($0.range.length, $1.range.location) }
    }

    /// Captures from the code inside Markdown fences that name a language,
    /// over a base that gives the code between them the text colour.
    private func fenceCaptures(in range: NSRange, text: String) -> [StyledRange] {
        guard let markdownTree else { return [] }
        return markdownTree.codeFences(in: range, text: text).flatMap { fence -> [StyledRange] in
            guard let language = EditorLanguage(fenceName: fence.language), language != .markdown,
                  let parser = fenceParser(for: language)
            else { return [] }
            let content = NSRange(location: fence.contentLocation, length: fence.contentLength)
            let captures = parser.captures(ofSnippet: content, text: text)
            return [(range: content, style: .syntax(.variable))]
                + Self.resolved(captures, style: SyntaxStyle.init(codeCapture:))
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
        colour(range) { fenceCaptures(in: range, text: text) }
    }

    /// Recolours `range`, normally the visible text.
    func highlight(_ range: NSRange, in text: String) {
        colour(range) { styledCaptures(in: range, text: text) }
    }

    /// Wider captures come first, so a delimiter inside a code block wins.
    private func colour(_ range: NSRange, with captures: () -> [StyledRange]) {
        guard let layoutManager, range.length > 0 else { return }
        layoutManager.removeTemporaryAttribute(.foregroundColor, forCharacterRange: range)
        for capture in captures() {
            let clipped = NSIntersectionRange(capture.range, range)
            guard clipped.length > 0, let color = capture.style.color(in: theme) else { continue }
            layoutManager.addTemporaryAttribute(.foregroundColor, value: color, forCharacterRange: clipped)
        }
    }
}
