import Foundation

/// One edit a command makes: replace `range` with `text`, then select `selection`.
struct TextReplacement: Equatable {
    let range: NSRange
    let text: String
    let selection: NSRange
}

/// How a language writes a line comment.
public struct CommentSyntax: Equatable, Sendable {
    let prefix: String
    var suffix = ""
}

/// The Markdown formatting and line commands as pure text rules, so they
/// can be tested without a view. Every rule keeps the file's own line breaks.
enum TextCommands {
    // MARK: Markdown

    /// Bold, italic and inline code: wraps the selection in `marker`, or
    /// removes the marker when the selection already has it on both sides.
    static func toggleWrap(_ marker: String, in text: NSString, selection: NSRange) -> TextReplacement {
        let length = (marker as NSString).length
        let selected = text.substring(with: selection)
        let before = NSRange(location: selection.location - length, length: length)
        let after = NSRange(location: NSMaxRange(selection), length: length)
        if before.location >= 0, NSMaxRange(after) <= text.length,
           text.substring(with: before) == marker, text.substring(with: after) == marker
        {
            let outer = NSRange(location: before.location, length: selection.length + 2 * length)
            return TextReplacement(
                range: outer,
                text: selected,
                selection: NSRange(location: outer.location, length: selection.length)
            )
        }
        if selected.count >= 2 * marker.count, selected.hasPrefix(marker), selected.hasSuffix(marker) {
            let inner = String(selected.dropFirst(marker.count).dropLast(marker.count))
            return TextReplacement(
                range: selection,
                text: inner,
                selection: NSRange(location: selection.location, length: (inner as NSString).length)
            )
        }
        return TextReplacement(
            range: selection,
            text: marker + selected + marker,
            selection: NSRange(location: selection.location + length, length: selection.length)
        )
    }

    /// `[text](url)`, with the part still to fill in selected.
    static func link(in text: NSString, selection: NSRange) -> TextReplacement {
        let selected = text.substring(with: selection)
        if selected.isEmpty {
            let placeholder = String(localized: "link text")
            return TextReplacement(
                range: selection,
                text: "[\(placeholder)](url)",
                selection: NSRange(location: selection.location + 1, length: (placeholder as NSString).length)
            )
        }
        let urlStart = selection.location + (selected as NSString).length + 3
        return TextReplacement(
            range: selection,
            text: "[\(selected)](url)",
            selection: NSRange(location: urlStart, length: 3)
        )
    }

    /// Turns each line into a task, or ticks and unticks existing tasks.
    static func toggleTask(in text: NSString, selection: NSRange) -> TextReplacement {
        transformLines(in: text, selection: selection) { line in
            let indent = Indentation.leadingWhitespace(of: line)
            var rest = Substring(line.dropFirst(indent.count))
            var bullet = ""
            if let first = rest.first, "-*+".contains(first), rest.dropFirst().first == " " {
                bullet = String(rest.prefix(2))
                rest = rest.dropFirst(2)
            }
            if rest.hasPrefix("[ ] ") { return indent + bullet + "[x] " + rest.dropFirst(4) }
            if rest.hasPrefix("[x] ") || rest.hasPrefix("[X] ") { return indent + bullet + "[ ] " + rest.dropFirst(4) }
            return indent + (bullet.isEmpty ? "- " : bullet) + "[ ] " + rest
        }
    }

    /// Makes each line a heading of `level` (1 to 6), or body text for 0.
    static func setHeading(_ level: Int, in text: NSString, selection: NSRange) -> TextReplacement {
        transformLines(in: text, selection: selection) { line in
            let body = line.drop { $0 == "#" }.drop { $0 == " " }
            let content = line.hasPrefix("#") ? String(body) : line
            return level > 0 ? String(repeating: "#", count: level) + " " + content : content
        }
    }

    // MARK: Lines

    /// Comments the lines out, or back in when every non-empty line is commented.
    static func toggleComment(_ syntax: CommentSyntax, in text: NSString, selection: NSRange) -> TextReplacement {
        let lines = text.substring(with: text.lineRange(for: selection))
        let contents = splitLines(lines).map(\.content).filter { !$0.trimmingCharacters(in: .whitespaces).isEmpty }
        let isCommented = !contents.isEmpty && contents.allSatisfy { line in
            line.drop { $0 == " " || $0 == "\t" }.hasPrefix(syntax.prefix)
        }
        let indent = contents.map { Indentation.leadingWhitespace(of: $0) }.min { $0.count < $1.count } ?? ""
        return transformLines(in: text, selection: selection) { line in
            guard !line.trimmingCharacters(in: .whitespaces).isEmpty else { return line }
            if isCommented { return uncomment(line, syntax) }
            let suffix = syntax.suffix.isEmpty ? "" : " " + syntax.suffix
            return indent + syntax.prefix + " " + line.dropFirst(indent.count) + suffix
        }
    }

    private static func uncomment(_ line: String, _ syntax: CommentSyntax) -> String {
        let indent = Indentation.leadingWhitespace(of: line)
        var rest = String(line.dropFirst(indent.count).dropFirst(syntax.prefix.count))
        if rest.hasPrefix(" ") { rest.removeFirst() }
        if !syntax.suffix.isEmpty, rest.hasSuffix(syntax.suffix) {
            rest = String(rest.dropLast(syntax.suffix.count))
            if rest.hasSuffix(" ") { rest.removeLast() }
        }
        return indent + rest
    }

    /// Puts a copy of the selected lines under them and selects the copy.
    static func duplicateLines(in text: NSString, selection: NSRange, lineEnding: String) -> TextReplacement {
        let lines = text.lineRange(for: selection)
        let block = text.substring(with: lines)
        let end = NSMaxRange(lines)
        // The last line of the file has no break: the copy needs one before it.
        let separator = endsWithBreak(block) ? "" : lineEnding
        let copyStart = end + (separator as NSString).length
        return TextReplacement(
            range: NSRange(location: end, length: 0),
            text: separator + block,
            selection: NSRange(location: copyStart + (selection.location - lines.location), length: selection.length)
        )
    }

    /// Swaps the selected lines with the line above or below; nil at the edge.
    static func moveLines(up: Bool, in text: NSString, selection: NSRange, lineEnding: String) -> TextReplacement? {
        let lines = text.lineRange(for: selection)
        if up {
            guard lines.location > 0 else { return nil }
            let above = text.lineRange(for: NSRange(location: lines.location - 1, length: 0))
            return swap(
                LinePair(first: above, second: lines, movesSecond: true),
                in: text,
                lineEnding: lineEnding,
                selection: selection
            )
        }
        guard NSMaxRange(lines) < text.length else { return nil }
        let below = text.lineRange(for: NSRange(location: NSMaxRange(lines), length: 0))
        return swap(
            LinePair(first: lines, second: below, movesSecond: false),
            in: text,
            lineEnding: lineEnding,
            selection: selection
        )
    }

    /// Two neighbouring blocks of lines; the selection is in the one that moves.
    private struct LinePair {
        let first: NSRange
        let second: NSRange
        let movesSecond: Bool
    }

    private static func swap(
        _ pair: LinePair,
        in text: NSString,
        lineEnding: String,
        selection: NSRange
    ) -> TextReplacement {
        let first = pair.first, second = pair.second, selectSecond = pair.movesSecond
        var top = text.substring(with: first)
        var bottom = text.substring(with: second)
        // The block that ends the file may have no break; the order changes, the breaks stay.
        if !endsWithBreak(bottom) {
            bottom += lineEnding
            top = String(top.dropLast(trailingBreak(of: top).count))
        }
        let whole = NSRange(location: first.location, length: NSMaxRange(second) - first.location)
        let moved = selectSecond ? second : first
        let offset = selection.location - moved.location
        let newStart = selectSecond ? first.location : first.location + (bottom as NSString).length
        return TextReplacement(
            range: whole,
            text: bottom + top,
            selection: NSRange(location: newStart + offset, length: selection.length)
        )
    }

    // MARK: Helpers

    /// Applies `transform` to each whole line under the selection, keeping
    /// line breaks; the result is selected (or the caret kept on its line).
    static func transformLines(
        in text: NSString,
        selection: NSRange,
        _ transform: (String) -> String
    ) -> TextReplacement {
        let lines = text.lineRange(for: selection)
        let parts = splitLines(text.substring(with: lines))
        let replaced = parts.map { transform($0.content) + $0.lineBreak }.joined()
        let newLength = (replaced as NSString).length
        if selection.length == 0, parts.count == 1 {
            let caret = min(
                lines.location + newLength - (parts[0].lineBreak as NSString).length,
                max(lines.location, selection.location + newLength - lines.length)
            )
            return TextReplacement(range: lines, text: replaced, selection: NSRange(location: caret, length: 0))
        }
        return TextReplacement(
            range: lines,
            text: replaced,
            selection: NSRange(location: lines.location, length: newLength)
        )
    }

    struct Line {
        let content: String
        let lineBreak: String
    }

    static func splitLines(_ text: String) -> [Line] {
        var lines: [Line] = []
        var current = ""
        for character in text {
            if character == "\n" || character == "\r\n" || character == "\r" {
                lines.append(Line(content: current, lineBreak: String(character)))
                current = ""
            } else {
                current.append(character)
            }
        }
        if !current.isEmpty || lines.isEmpty { lines.append(Line(content: current, lineBreak: "")) }
        return lines
    }

    private static func endsWithBreak(_ text: String) -> Bool {
        !trailingBreak(of: text).isEmpty
    }

    private static func trailingBreak(of text: String) -> String {
        guard let last = text.last, last == "\n" || last == "\r\n" || last == "\r" else { return "" }
        return String(last)
    }
}
