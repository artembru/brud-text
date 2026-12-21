import Foundation

/// Closing brackets and quotes as they are typed, as pure text rules.
enum AutoPair {
    static let pairs: [Character: Character] = ["(": ")", "[": "]", "{": "}", "\"": "\"", "'": "'", "`": "`"]
    private static let closers: Set<Character> = [")", "]", "}", "\"", "'", "`"]

    /// What typing `typed` should do instead of a plain insert, or nil for a
    /// plain insert.
    static func insert(_ typed: String, in text: NSString, selection: NSRange) -> TextReplacement? {
        guard typed.count == 1, let character = typed.first else { return nil }
        let next = Self.character(at: NSMaxRange(selection), in: text)
        // Typing the closer that is already there steps over it.
        if selection.length == 0, closers.contains(character), next == character {
            return TextReplacement(
                range: selection,
                text: "",
                selection: NSRange(location: selection.location + 1, length: 0)
            )
        }
        guard let closer = pairs[character] else { return nil }
        if selection.length > 0 {
            let inner = text.substring(with: selection)
            return TextReplacement(
                range: selection,
                text: "\(character)\(inner)\(closer)",
                selection: NSRange(location: selection.location + 1, length: selection.length)
            )
        }
        // Only before a space, a closer or the end, so typing inside a word stays plain.
        if let next, !next.isWhitespace, !closers.contains(next) { return nil }
        // An apostrophe or quote right after a letter is not an opening quote ("don't").
        if character == closer, let previous = Self.character(at: selection.location - 1, in: text),
           previous.isLetter || previous.isNumber
        {
            return nil
        }
        return TextReplacement(
            range: selection,
            text: "\(character)\(closer)",
            selection: NSRange(location: selection.location + 1, length: 0)
        )
    }

    /// Backspace between an empty pair removes both halves.
    static func deleteBackward(in text: NSString, selection: NSRange) -> TextReplacement? {
        guard selection.length == 0, selection.location > 0,
              let previous = character(at: selection.location - 1, in: text),
              let next = character(at: selection.location, in: text),
              pairs[previous] == next
        else { return nil }
        return TextReplacement(
            range: NSRange(location: selection.location - 1, length: 2),
            text: "",
            selection: NSRange(location: selection.location - 1, length: 0)
        )
    }

    private static func character(at location: Int, in text: NSString) -> Character? {
        guard location >= 0, location < text.length else { return nil }
        return Character(text.substring(with: text.rangeOfComposedCharacterSequence(at: location)))
    }
}
