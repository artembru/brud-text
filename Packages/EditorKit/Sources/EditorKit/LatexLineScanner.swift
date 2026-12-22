import Foundation
import MarkdownKit

/// What a LaTeX line starts inside of.
enum LatexState: Equatable {
    case text
    case math(MathEnd)
    /// Literal text up to `\end{environment}`.
    case verbatim(environment: String)

    /// What closes the math that is open.
    enum MathEnd: Equatable {
        case dollar
        case doubleDollar
        case parenthesis
        case bracket
        case environment(String)
    }
}

/// Splits one line of LaTeX, its line break included, into captures that
/// never overlap, and works out the state the next line starts in.
struct LatexLineScanner {
    private let characters: [unichar]
    /// Where the line starts in the document.
    private let offset: Int
    private var position = 0
    /// Start of the characters no capture covers yet; in math they get one.
    private var pending = 0
    private(set) var state: LatexState
    private(set) var captures: [SyntaxCapture] = []

    init(characters: [unichar], offset: Int, state: LatexState) {
        self.characters = characters
        self.offset = offset
        self.state = state
    }

    mutating func scan() {
        // A blank line ends a paragraph and any math in it, as in TeX, so a
        // stray "$" never colours the rest of the document.
        if case .math = state, characters.allSatisfy(CharacterCode.isSpace) { state = .text }
        while position < characters.count {
            if case let .verbatim(environment) = state {
                scanVerbatim(in: environment)
                continue
            }
            switch characters[position] {
            case CharacterCode.percent: emit(.comment, to: endOfContent)
            case CharacterCode.backslash: scanCommand()
            case CharacterCode.dollar: scanDollar()
            case CharacterCode.openBrace, CharacterCode.closeBrace, CharacterCode.openBracket,
                 CharacterCode.closeBracket:
                emit(.bracket, to: position + 1)
            case CharacterCode.ampersand: emit(.separator, to: position + 1)
            default: position += 1
            }
        }
        flushPending()
    }

    // MARK: Captures

    private mutating func emit(_ token: Token, to end: Int) {
        flushPending()
        if end > position {
            captures.append(SyntaxCapture(name: token.rawValue, location: offset + position, length: end - position))
        }
        position = end
        pending = end
    }

    private mutating func flushPending() {
        if case .math = state, position > pending {
            captures.append(SyntaxCapture(
                name: Token.math.rawValue,
                location: offset + pending,
                length: position - pending
            ))
        }
        pending = position
    }

    // MARK: Math

    private mutating func scanDollar() {
        let isDouble = character(at: position + 1) == CharacterCode.dollar
        switch state {
        case .text:
            emit(.delimiter, to: position + (isDouble ? 2 : 1))
            state = .math(isDouble ? .doubleDollar : .dollar)
        case .math(.dollar):
            emit(.delimiter, to: position + 1)
            state = .text
        case .math(.doubleDollar) where isDouble:
            emit(.delimiter, to: position + 2)
            state = .text
        default: // "$" inside \text{…} in display math
            emit(.delimiter, to: position + 1)
        }
    }

    /// `\(`, `\[` and their closers, or an escape such as `\%`.
    private mutating func scanSymbol(_ symbol: unichar) {
        let next: LatexState? = switch (symbol, state) {
        case (CharacterCode.openParenthesis, .text): .math(.parenthesis)
        case (CharacterCode.openBracket, .text): .math(.bracket)
        case (CharacterCode.closeParenthesis, .math(.parenthesis)), (CharacterCode.closeBracket, .math(.bracket)): .text
        default: nil
        }
        let length = UTF16.isLeadSurrogate(symbol) ? 3 : 2
        emit(next == nil ? .escape : .delimiter, to: min(position + length, characters.count))
        if let next { state = next }
    }

    // MARK: Commands

    private mutating func scanCommand() {
        guard let symbol = character(at: position + 1), !CharacterCode.isSpace(symbol) else {
            return emit(.command, to: position + 1)
        }
        guard CharacterCode.isLetter(symbol) else { return scanSymbol(symbol) }
        var end = position + 1
        while let letter = character(at: end), CharacterCode.isLetter(letter) { end += 1 }
        switch string(from: position + 1, to: end) {
        case "begin": scanEnvironment(commandEnd: end, opens: true)
        case "end": scanEnvironment(commandEnd: end, opens: false)
        case "verb": scanInlineVerbatim(commandEnd: end, takesOptions: false)
        case "lstinline": scanInlineVerbatim(commandEnd: end, takesOptions: true)
        default:
            // "\section*"; in math a star after a command is a product.
            emit(.command, to: state == .text && character(at: end) == CharacterCode.star ? end + 1 : end)
        }
    }

    private mutating func scanEnvironment(commandEnd: Int, opens: Bool) {
        emit(.command, to: commandEnd)
        guard character(at: commandEnd) == CharacterCode.openBrace,
              let nameEnd = firstIndex(of: CharacterCode.closeBrace, from: commandEnd)
        else { return }
        let name = string(from: commandEnd + 1, to: nameEnd)
        emit(.bracket, to: commandEnd + 1)
        emit(.environment, to: nameEnd)
        emit(.bracket, to: nameEnd + 1)
        if opens, LatexEnvironments.verbatim.contains(name) {
            state = .verbatim(environment: name)
        } else if opens, LatexEnvironments.math.contains(name) {
            state = .math(.environment(name))
        } else if !opens, state == .math(.environment(name)) {
            state = .text
        }
    }

    // MARK: Verbatim

    private mutating func scanVerbatim(in environment: String) {
        let closer = Array("\\end{\(environment)}".utf16)
        var end = position
        while end + closer.count <= characters.count, !characters[end...].starts(with: closer) { end += 1 }
        guard end + closer.count <= characters.count else { return emit(.verbatim, to: characters.count) }
        emit(.verbatim, to: end)
        state = .text // the closer itself is scanned as a command
    }

    /// `\verb|…|`, `\verb*|…|` and `\lstinline[…]|…|` or `{…}`, on one line.
    private mutating func scanInlineVerbatim(commandEnd: Int, takesOptions: Bool) {
        var opener = commandEnd
        if !takesOptions, character(at: opener) == CharacterCode.star { opener += 1 }
        if takesOptions, character(at: opener) == CharacterCode.openBracket,
           let optionsEnd = firstIndex(of: CharacterCode.closeBracket, from: opener)
        {
            opener = optionsEnd + 1
        }
        guard let delimiter = character(at: opener), !CharacterCode.isSpace(delimiter) else {
            return emit(.command, to: commandEnd)
        }
        let closer = takesOptions && delimiter == CharacterCode.openBrace ? CharacterCode.closeBrace : delimiter
        emit(.command, to: opener)
        emit(.delimiter, to: opener + 1)
        let end = firstIndex(of: closer, from: position)
        emit(.verbatim, to: end ?? endOfContent)
        if let end { emit(.delimiter, to: end + 1) }
    }

    // MARK: Characters

    private func character(at index: Int) -> unichar? {
        index < characters.count ? characters[index] : nil
    }

    private func firstIndex(of character: unichar, from start: Int) -> Int? {
        characters[start...].firstIndex(of: character)
    }

    private func string(from start: Int, to end: Int) -> String {
        String(decoding: characters[start ..< end], as: UTF16.self)
    }

    /// The end of the line without its line break.
    private var endOfContent: Int {
        (characters.lastIndex { $0 != CharacterCode.lineFeed && $0 != CharacterCode.carriageReturn } ?? -1) + 1
    }
}

/// What a capture is, as the name `SyntaxStyle` knows it by.
private enum Token: String {
    case comment
    case command = "tag"
    case environment = "attribute"
    case bracket = "punctuation.bracket"
    case delimiter = "punctuation.delimiter"
    case separator = "operator"
    case escape = "string.escape"
    case math = "string"
    case verbatim = "text.literal"
}

private enum LatexEnvironments {
    static let verbatim: Set<String> = ["verbatim", "verbatim*", "Verbatim", "lstlisting", "minted"]
    static let math: Set<String> = [
        "math", "displaymath", "equation", "equation*", "align", "align*", "alignat", "alignat*",
        "flalign", "flalign*", "gather", "gather*", "multline", "multline*", "eqnarray", "eqnarray*",
    ]
}

private enum CharacterCode {
    static let lineFeed: unichar = 0x0A
    static let carriageReturn: unichar = 0x0D
    static let dollar: unichar = 0x24
    static let percent: unichar = 0x25
    static let ampersand: unichar = 0x26
    static let openParenthesis: unichar = 0x28
    static let closeParenthesis: unichar = 0x29
    static let star: unichar = 0x2A
    static let openBracket: unichar = 0x5B
    static let backslash: unichar = 0x5C
    static let closeBracket: unichar = 0x5D
    static let openBrace: unichar = 0x7B
    static let closeBrace: unichar = 0x7D

    static func isSpace(_ character: unichar) -> Bool {
        character == 0x20 || character == 0x09 || character == lineFeed || character == carriageReturn
    }

    /// "@" too: packages and classes use it in command names.
    static func isLetter(_ character: unichar) -> Bool {
        (0x40 ... 0x5A).contains(character) || (0x61 ... 0x7A).contains(character)
    }
}
