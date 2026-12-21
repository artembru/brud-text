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

extension MarkdownSyntaxTree: HighlightingTree {
    func highlightCaptures(in range: NSRange, text: String) -> [SyntaxCapture] {
        captures(.highlights, in: range, text: text)
    }
}

/// An incrementally updated tree for a language with one grammar.
@MainActor
final class CodeSyntaxTree: HighlightingTree {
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
    /// captures; the result is not kept, since fences are small.
    func captures(ofSnippet included: NSRange, text: String) -> [SyntaxCapture] {
        let nsText = text as NSString
        let start = rowAndColumn(of: included.location, in: nsText)
        let end = rowAndColumn(of: included.upperBound, in: nsText)
        parser.includedRanges = [TSRange(
            points: Point(row: start.row, column: start.column * 2) ..< Point(row: end.row, column: end.column * 2),
            bytes: UInt32(included.location * 2) ..< UInt32(included.upperBound * 2)
        )]
        defer { parser.includedRanges = [] }
        guard let snippet = parser.parse(tree: nil as Tree?, string: text) else { return [] }
        let cursor = highlights.execute(in: snippet)
        cursor.setRange(included)
        return cursor.resolve(with: Predicate.Context(string: text)).highlights()
            .map { SyntaxCapture(name: $0.name, location: $0.range.location, length: $0.range.length) }
    }

    private func rowAndColumn(of offset: Int, in text: NSString) -> (row: Int, column: Int) {
        var row = 0, lineStart = 0
        text.enumerateSubstrings(
            in: NSRange(location: 0, length: offset),
            options: [.byLines, .substringNotRequired]
        ) { _, _, enclosing, _ in
            if enclosing.upperBound <= offset {
                row += 1
                lineStart = enclosing.upperBound
            }
        }
        return (row, offset - lineStart)
    }

    func highlightCaptures(in range: NSRange, text: String) -> [SyntaxCapture] {
        guard let tree else { return [] }
        let cursor = highlights.execute(in: tree)
        cursor.setRange(range)
        return cursor.resolve(with: Predicate.Context(string: text)).highlights()
            .map { SyntaxCapture(name: $0.name, location: $0.range.location, length: $0.range.length) }
    }
}
