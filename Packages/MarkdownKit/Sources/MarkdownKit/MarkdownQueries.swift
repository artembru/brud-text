import Foundation
import SwiftTreeSitter

/// The Markdown grammars and every query the tree runs, compiled once per
/// process: compiling takes about 35 ms, which each new tab used to pay.
/// Queries are read-only once built, so all documents share them.
@MainActor
struct MarkdownQueries {
    let blockLanguage: Language
    let inlineLanguage: Language
    let blockQueries: [MarkdownSyntaxTree.QueryKind: Query]
    let inlineQueries: [MarkdownSyntaxTree.QueryKind: Query]
    let inlineBlocks: Query
    let blockNodes: Query
    let codeFences: Query

    private static var compiled: MarkdownQueries?

    static func shared() throws -> MarkdownQueries {
        if let compiled { return compiled }
        let fresh = try MarkdownQueries()
        compiled = fresh
        return fresh
    }

    private init() throws {
        let grammars = try GrammarLoader.markdown()
        blockLanguage = grammars.block.language
        inlineLanguage = grammars.inline.language
        guard let blockHighlights = grammars.block.queries[.highlights],
              let inlineHighlights = grammars.inline.queries[.highlights]
        else { throw GrammarLoader.LoadError.missingQuery("highlights") }
        blockQueries = try [
            .highlights: blockHighlights,
            .richElements: Query(language: blockLanguage, data: Data(RichQueries.block.utf8)),
        ]
        inlineQueries = try [
            .highlights: inlineHighlights,
            .richElements: Query(language: inlineLanguage, data: Data(RichQueries.inline.utf8)),
        ]
        // Table cells hold inline text too (emphasis, code spans).
        inlineBlocks = try Query(language: blockLanguage, data: Data("[(inline) (pipe_table_cell)] @inline".utf8))
        blockNodes = try Query(language: blockLanguage, data: Data(Self.blockQuery.utf8))
        codeFences = try Query(
            language: blockLanguage,
            data: Data("(fenced_code_block (info_string (language) @language) (code_fence_content) @content)".utf8)
        )
    }

    private static let blockQuery = """
    [(paragraph) (atx_heading) (setext_heading) (fenced_code_block) (indented_code_block)
     (block_quote) (pipe_table) (thematic_break) (html_block) (list) (list_item)] @block
    """
}
