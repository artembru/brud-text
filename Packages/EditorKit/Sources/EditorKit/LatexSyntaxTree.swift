import Foundation
import MarkdownKit

/// LaTeX highlighting without a grammar (decision 0008): every line is
/// scanned on its own, given the state the line before it ended in. Only
/// those states are kept; the captures are made again for what is drawn.
@MainActor
final class LatexSyntaxTree: HighlightingTree, SnippetHighlighting {
    private var lines = LineIndex(text: "")
    /// The state at the start of each line.
    private var states: [LatexState] = [.text]

    func load(_ text: String) {
        let text = text as NSString
        lines = LineIndex(text: text)
        states = Array(repeating: .text, count: lines.lineCount)
        rescan(from: 0, settlingAfter: lines.lineCount, in: text)
    }

    func apply(_ edit: TextEdit, text: String) {
        let text = text as NSString
        // The line before the edit too: a "\n" typed after a "\r" joins them.
        let firstLine = lines.line(containing: max(0, edit.start.offset - 1))
        // Lines starting past the edit keep their text, so also their state
        // unless the line above them now ends differently.
        let untouched = lines.lineCount - lines.line(containing: edit.oldEnd.offset + 1) - 1
        lines.update(
            editedRange: NSRange(location: edit.start.offset, length: edit.newEnd.offset - edit.start.offset),
            changeInLength: edit.newEnd.offset - edit.oldEnd.offset,
            in: text
        )
        let firstUntouched = lines.lineCount - untouched
        states.replaceSubrange(
            (firstLine + 1) ..< (states.count - untouched),
            with: repeatElement(.text, count: firstUntouched - firstLine - 1)
        )
        rescan(from: firstLine, settlingAfter: firstUntouched, in: text)
    }

    func highlightCaptures(in range: NSRange, text: String) -> [SyntaxCapture] {
        let text = text as NSString
        let lastLine = lines.line(containing: max(range.location, range.upperBound - 1))
        return (lines.line(containing: range.location) ... lastLine)
            .flatMap { line -> [SyntaxCapture] in
                var scanner = scanner(forLine: line, in: text)
                scanner.scan()
                return scanner.captures
            }
            .filter { $0.location < range.upperBound && $0.location + $0.length > range.location }
    }

    func captures(ofSnippet included: NSRange, text: String) -> [SyntaxCapture] {
        let snippet = (text as NSString).substring(with: included)
        load(snippet)
        return highlightCaptures(in: NSRange(location: 0, length: included.length), text: snippet).map {
            SyntaxCapture(name: $0.name, location: $0.location + included.location, length: $0.length)
        }
    }

    /// Carries the state down from `firstLine`. From line `settled` on, the
    /// stored states are right again as soon as one of them matches.
    private func rescan(from firstLine: Int, settlingAfter settled: Int, in text: NSString) {
        for line in firstLine ..< lines.lineCount - 1 {
            var scanner = scanner(forLine: line, in: text)
            scanner.scan()
            if line + 1 >= settled, states[line + 1] == scanner.state { return }
            states[line + 1] = scanner.state
        }
    }

    private func scanner(forLine line: Int, in text: NSString) -> LatexLineScanner {
        let start = lines.lineStarts[line]
        let end = line + 1 < lines.lineCount ? lines.lineStarts[line + 1] : text.length
        var characters = [unichar](repeating: 0, count: end - start)
        text.getCharacters(&characters, range: NSRange(location: start, length: end - start))
        return LatexLineScanner(characters: characters, offset: start, state: states[line])
    }
}
