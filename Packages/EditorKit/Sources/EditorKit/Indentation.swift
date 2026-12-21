import Foundation

/// Text rules for indenting, kept free of views so they can be tested.
enum Indentation {
    /// Spaces that count as one indent level when shifting left.
    static let spacesPerLevel = 4

    /// The spaces and tabs at the start of `line`.
    static func leadingWhitespace(of line: String) -> String {
        String(line.prefix { $0 == " " || $0 == "\t" })
    }

    /// Adds one `unit` at the start of every line. An empty last line (after
    /// a trailing break) is left alone.
    static func shiftRight(_ lines: String, unit: String) -> String {
        mapLines(lines) { $0.isEmpty ? "" : unit + $0 }
    }

    /// Removes one tab, or up to `spacesPerLevel` spaces, from every line.
    static func shiftLeft(_ lines: String) -> String {
        mapLines(lines) { line in
            if line.hasPrefix("\t") { return String(line.dropFirst()) }
            let spaces = line.prefix { $0 == " " }.count
            return String(line.dropFirst(min(spaces, spacesPerLevel)))
        }
    }

    /// Applies `transform` to each line's content, keeping every line break
    /// ("\n", "\r\n" or "\r") exactly as it was.
    private static func mapLines(_ text: String, _ transform: (Substring) -> String) -> String {
        var result = ""
        var lineStart = text.startIndex
        var index = text.startIndex
        while index < text.endIndex {
            let character = text[index]
            if character == "\n" || character == "\r\n" || character == "\r" {
                result += transform(text[lineStart ..< index]) + String(character)
                lineStart = text.index(after: index)
            }
            index = text.index(after: index)
        }
        result += transform(text[lineStart...])
        return result
    }
}
