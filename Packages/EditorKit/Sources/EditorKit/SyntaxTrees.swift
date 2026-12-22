import Foundation
import MarkdownKit
import SwiftTreeSitter

/// What the highlighter needs from a parsed text, whatever its language.
@MainActor
protocol HighlightingTree: AnyObject {
    func load(_ text: String)
    func apply(_ edit: TextEdit, text: String)
    func highlightCaptures(in range: NSRange, text: String) -> [SyntaxCapture]
}

/// What colours the code inside a Markdown fence.
@MainActor
protocol SnippetHighlighting {
    /// The captures of `included` (a fence's content), in document offsets.
    func captures(ofSnippet included: NSRange, text: String) -> [SyntaxCapture]
}

extension MarkdownSyntaxTree: HighlightingTree {
    func highlightCaptures(in range: NSRange, text: String) -> [SyntaxCapture] {
        captures(.highlights, in: range, text: text)
    }
}

/// An incrementally updated tree for a language with one grammar.
@MainActor
final class CodeSyntaxTree: HighlightingTree, SnippetHighlighting {
    private let parser = Parser()
    private var tree: MutableTree?
    private let highlights: Query

    init(language: EditorLanguage) throws {
        let configuration = try CodeGrammar.configuration(for: language)
        try parser.setLanguage(configuration.language)
        highlights = configuration.highlights
    }

    func load(_ text: String) {
        tree = parser.parse(tree: nil as Tree?, string: text)
    }

    func apply(_ edit: TextEdit, text: String) {
        func point(_ position: TextEdit.Position) -> Point {
            Point(row: position.row, column: position.column * 2) // the parser reads UTF-16
        }
        tree?.edit(InputEdit(
            startByte: edit.start.offset * 2,
            oldEndByte: edit.oldEnd.offset * 2,
            newEndByte: edit.newEnd.offset * 2,
            startPoint: point(edit.start),
            oldEndPoint: point(edit.oldEnd),
            newEndPoint: point(edit.newEnd)
        ))
        tree = parser.parse(tree: tree, string: text)
    }

    /// Parses only `included` (a code fence's content) and returns its
    /// captures in document offsets; the result is not kept, since fences
    /// are small. The snippet is parsed on its own: handing the parser the
    /// whole document copied all of it for every fence drawn.
    func captures(ofSnippet included: NSRange, text: String) -> [SyntaxCapture] {
        let snippet = (text as NSString).substring(with: included)
        guard let tree = parser.parse(tree: nil as Tree?, string: snippet) else { return [] }
        let cursor = highlights.execute(in: tree)
        return cursor.resolve(with: Predicate.Context(string: snippet)).highlights()
            .map {
                SyntaxCapture(name: $0.name, location: $0.range.location + included.location, length: $0.range.length)
            }
    }

    func highlightCaptures(in range: NSRange, text: String) -> [SyntaxCapture] {
        guard let tree else { return [] }
        let cursor = highlights.execute(in: tree)
        cursor.setRange(range)
        return cursor.resolve(with: Predicate.Context(string: text)).highlights()
            .map { SyntaxCapture(name: $0.name, location: $0.range.location, length: $0.range.length) }
    }
}
