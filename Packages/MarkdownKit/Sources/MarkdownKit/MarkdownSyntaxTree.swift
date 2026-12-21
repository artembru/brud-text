import Foundation
import SwiftTreeSitter

/// The parsed structure of a Markdown text, kept in step edit by edit.
///
/// Markdown is two grammars. The block tree is updated incrementally on every
/// edit. Inline text is parsed afresh for the queried range only, so a
/// structural edit can never leave stale inline ranges behind (decision 0005).
@MainActor
public final class MarkdownSyntaxTree {
    /// Which captures a query returns: colours for source mode, or the
    /// elements rich mode styles.
    public enum QueryKind: Sendable {
        case highlights
        case richElements
    }

    private let blockParser = Parser()
    private let inlineParser = Parser()
    private var blockTree: MutableTree?
    private let blockQueries: [QueryKind: Query]
    private let inlineQueries: [QueryKind: Query]
    private let inlineBlocks: Query
    private let codeFences: Query
    private let blockNodes: Query

    public init() throws {
        let grammars = try GrammarLoader.markdown()
        try blockParser.setLanguage(grammars.block.language)
        try inlineParser.setLanguage(grammars.inline.language)
        guard let blockHighlights = grammars.block.queries[.highlights],
              let inlineHighlights = grammars.inline.queries[.highlights]
        else { throw GrammarLoader.LoadError.missingQuery("highlights") }
        blockQueries = try [
            .highlights: blockHighlights,
            .richElements: Query(language: grammars.block.language, data: Data(RichQueries.block.utf8)),
        ]
        inlineQueries = try [
            .highlights: inlineHighlights,
            .richElements: Query(language: grammars.inline.language, data: Data(RichQueries.inline.utf8)),
        ]
        // Table cells hold inline text too (emphasis, code spans).
        inlineBlocks = try Query(
            language: grammars.block.language,
            data: Data("[(inline) (pipe_table_cell)] @inline".utf8)
        )
        blockNodes = try Query(language: grammars.block.language, data: Data(Self.blockQuery.utf8))
        codeFences = try Query(
            language: grammars.block.language,
            data: Data("(fenced_code_block (info_string (language) @language) (code_fence_content) @content)".utf8)
        )
    }

    public func load(_ text: String) {
        blockTree = blockParser.parse(tree: nil as Tree?, string: text)
    }

    /// Tells the parser about one edit, then reparses only what it touched.
    public func apply(_ edit: TextEdit, text: String) {
        func point(_ position: TextEdit.Position) -> Point {
            Point(row: position.row, column: position.column * 2) // the parser reads UTF-16
        }
        blockTree?.edit(InputEdit(
            startByte: edit.start.offset * 2,
            oldEndByte: edit.oldEnd.offset * 2,
            newEndByte: edit.newEnd.offset * 2,
            startPoint: point(edit.start),
            oldEndPoint: point(edit.oldEnd),
            newEndPoint: point(edit.newEnd)
        ))
        blockTree = blockParser.parse(tree: blockTree, string: text)
    }

    /// Captures overlapping `range` from both grammars.
    public func captures(_ kind: QueryKind, in range: NSRange, text: String) -> [SyntaxCapture] {
        guard let blockTree, let blockQuery = blockQueries[kind], let inlineQuery = inlineQueries[kind] else {
            return []
        }
        var captures = run(blockQuery, on: blockTree, in: range, text: text)
        let inlineRanges = inlineBlocks.execute(in: blockTree).limited(to: range)
            .flatMap { match in match.captures.map(\.node.tsRange) }
            .sorted { $0.bytes.lowerBound < $1.bytes.lowerBound }
        if !inlineRanges.isEmpty {
            inlineParser.includedRanges = inlineRanges
            if let inlineTree = inlineParser.parse(tree: nil as Tree?, string: text) {
                captures += run(inlineQuery, on: inlineTree, in: range, text: text)
            }
        }
        return captures
    }

    private static let blockQuery = """
    [(paragraph) (atx_heading) (setext_heading) (fenced_code_block) (indented_code_block)
     (block_quote) (pipe_table) (thematic_break) (html_block) (list) (list_item)] @block
    """

    /// The movable blocks in document order: elements not inside another
    /// block (a whole list counts as one), and the items of those lists,
    /// each spanning its lines plus the blank lines after it. List items are
    /// grouped by their list; top-level blocks share group 0. A list comes
    /// before its own items, so the last block containing an offset is the
    /// innermost.
    public func blocks(in text: String) -> [MarkdownBlock] {
        guard let blockTree else { return [] }
        let blockTypes: Set = [
            "paragraph", "atx_heading", "setext_heading", "fenced_code_block", "indented_code_block",
            "block_quote", "pipe_table", "thematic_break", "html_block", "list_item",
        ]
        let nsText = text as NSString
        var blocks: [MarkdownBlock] = []
        for match in blockNodes.execute(in: blockTree) {
            guard let node = match.captures.first?.node else { continue }
            var ancestor = node.parent
            var insideBlock = false
            while let current = ancestor {
                if let type = current.nodeType, blockTypes.contains(type) { insideBlock = true; break }
                ancestor = current.parent
            }
            guard !insideBlock else { continue }
            let group = node.nodeType == "list_item" ? Int(truncatingIfNeeded: node.parent?.id ?? 0) : 0
            let start = nsText.lineRange(for: NSRange(location: node.range.location, length: 0)).location
            var end = NSMaxRange(node.range)
            // Trailing blank lines travel with the block.
            while end < nsText.length, let line = Optional(nsText.lineRange(for: NSRange(location: end, length: 0))),
                  nsText.substring(with: line).trimmingCharacters(in: .whitespacesAndNewlines).isEmpty,
                  line.length > 0
            {
                end = NSMaxRange(line)
            }
            blocks.append(MarkdownBlock(location: start, length: end - start, group: group))
        }
        return blocks
    }

    /// A fenced code block that names its language, e.g. ```swift.
    public struct CodeFence: Sendable, Equatable {
        public let language: String
        public let contentLocation: Int
        public let contentLength: Int
    }

    /// Fenced code blocks with a language that overlap `range`.
    public func codeFences(in range: NSRange, text: String) -> [CodeFence] {
        guard let blockTree else { return [] }
        let cursor = codeFences.execute(in: blockTree)
        cursor.setRange(range)
        let nsText = text as NSString
        return cursor.compactMap { match -> CodeFence? in
            guard let language = match.captures(named: "language").first?.node.range,
                  let content = match.captures(named: "content").first?.node.range
            else { return nil }
            return CodeFence(
                language: nsText.substring(with: language).lowercased(),
                contentLocation: content.location,
                contentLength: content.length
            )
        }
    }

    private func run(_ query: Query, on tree: MutableTree, in range: NSRange, text: String) -> [SyntaxCapture] {
        query.execute(in: tree).limited(to: range)
            .resolve(with: Predicate.Context(string: text))
            .highlights()
            .map { SyntaxCapture(name: $0.name, location: $0.range.location, length: $0.range.length) }
    }
}

private extension QueryCursor {
    func limited(to range: NSRange) -> QueryCursor {
        setRange(range)
        return self
    }
}
