import Foundation

/// Word, character and line counts for the status bar.
public struct TextStatistics: Equatable, Sendable {
    public let words: Int
    /// User-perceived characters, line breaks not counted.
    public let characters: Int
    public let lines: Int

    /// Above this many UTF-16 units, characters are counted as Unicode
    /// scalars: counting graphemes in a very large file takes too long, and
    /// the two agree for nearly all text.
    static let graphemeLimit = 1_000_000

    /// Counts words and lines in one pass over the scalars, so a 10 MB file
    /// takes milliseconds.
    public init(counting text: String) {
        var words = 0, breaks = 0, scalars = 0
        var inWord = false, previousWasCR = false
        for scalar in text.unicodeScalars {
            let isBreak = scalar == "\n" || scalar == "\r"
            // "\r\n" is one line break.
            if isBreak, !(scalar == "\n" && previousWasCR) { breaks += 1 }
            previousWasCR = scalar == "\r"
            if !isBreak { scalars += 1 }
            let isSpace = isBreak || scalar.properties.isWhitespace
            if !isSpace, !inWord { words += 1 }
            inWord = !isSpace
        }
        self.words = words
        lines = breaks + 1
        characters = text.utf16.count > Self.graphemeLimit
            ? scalars
            : text.reduce(0) { count, character in character.isNewline ? count : count + 1 }
    }
}
