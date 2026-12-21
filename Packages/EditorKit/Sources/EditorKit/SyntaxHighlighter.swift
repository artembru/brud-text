import AppKit
import SwiftTreeSitter
import ThemeKit

/// Keeps a tree-sitter tree in step with the text and colours what is on
/// screen. Colours are temporary layout attributes, so highlighting never
/// enters the undo stack or the file.
///
/// Markdown is parsed in two passes. The block tree is updated incrementally
/// on every edit. Inline text is parsed afresh for the queried range only, so
/// a structural edit can never leave stale inline ranges behind.
@MainActor
final class SyntaxHighlighter {
    private let blockParser = Parser()
    private let inlineParser = Parser()
    private var blockTree: MutableTree?
    private let blockHighlights: Query
    private let inlineHighlights: Query
    private let inlineBlocks: Query
    private weak var layoutManager: NSLayoutManager?
    private var theme: Theme

    init(language: EditorLanguage, layoutManager: NSLayoutManager, theme: Theme) throws {
        guard language == .markdown else { throw GrammarLoader.LoadError.noGrammar(language) }
        let grammars = try GrammarLoader.markdown()
        try blockParser.setLanguage(grammars.block.language)
        try inlineParser.setLanguage(grammars.inline.language)
        guard let blockHighlights = grammars.block.queries[.highlights],
              let inlineHighlights = grammars.inline.queries[.highlights]
        else { throw GrammarLoader.LoadError.noGrammar(language) }
        self.blockHighlights = blockHighlights
        self.inlineHighlights = inlineHighlights
        inlineBlocks = try Query(language: grammars.block.language, data: Data("(inline) @inline".utf8))
        self.layoutManager = layoutManager
        self.theme = theme
    }

    func load(_ text: String) {
        blockTree = blockParser.parse(tree: nil as Tree?, string: text)
    }

    /// Tells the parser about one edit, then reparses only what it touched.
    func didEdit(_ edit: TextEdit, text: String) {
        blockTree?.edit(InputEdit(
            startByte: edit.start.offset * 2, // the parser reads UTF-16
            oldEndByte: edit.oldEnd.offset * 2,
            newEndByte: edit.newEnd.offset * 2,
            startPoint: edit.start.point,
            oldEndPoint: edit.oldEnd.point,
            newEndPoint: edit.newEnd.point
        ))
        blockTree = blockParser.parse(tree: blockTree, string: text)
    }

    func apply(_ theme: Theme) {
        self.theme = theme
    }

    /// The styled captures overlapping `range`, widest first.
    func styledCaptures(in range: NSRange, text: String) -> [(range: NSRange, style: SyntaxStyle)] {
        guard let blockTree else { return [] }
        var highlights = captures(of: blockHighlights, in: blockTree, range: range, text: text)

        let inlineRanges = inlineBlocks.execute(in: blockTree).limited(to: range)
            .flatMap { match in match.captures.map(\.node.tsRange) }
            .sorted { $0.bytes.lowerBound < $1.bytes.lowerBound }
        if !inlineRanges.isEmpty {
            inlineParser.includedRanges = inlineRanges
            if let inlineTree = inlineParser.parse(tree: nil as Tree?, string: text) {
                highlights += captures(of: inlineHighlights, in: inlineTree, range: range, text: text)
            }
        }
        return highlights
            .compactMap { highlight in SyntaxStyle(captureName: highlight.name).map { (highlight.range, $0) } }
            .sorted { $0.range.length > $1.range.length }
    }

    private func captures(of query: Query, in tree: MutableTree, range: NSRange, text: String) -> [NamedRange] {
        query.execute(in: tree).limited(to: range)
            .resolve(with: Predicate.Context(string: text))
            .highlights()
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

private extension QueryCursor {
    func limited(to range: NSRange) -> QueryCursor {
        setRange(range)
        return self
    }
}

/// One edit in UTF-16 offsets with tree-sitter points (row, UTF-16 column × 2).
struct TextEdit {
    struct Position {
        let offset: Int
        let point: Point
    }

    let start: Position
    let oldEnd: Position
    let newEnd: Position
}
