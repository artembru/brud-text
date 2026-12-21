/// The line break a file uses. New lines typed in the editor use the file's
/// own break, so a Windows file does not end up with mixed endings.
public enum LineEnding: Equatable, Sendable, CaseIterable {
    case lf
    case crlf
    case cr

    public var characters: String {
        switch self {
        case .lf: "\n"
        case .crlf: "\r\n"
        case .cr: "\r"
        }
    }

    /// The most common break in `text`; LF for text with none, and when
    /// counts tie, in the order LF, CR LF, CR.
    public static func detect(in text: String) -> LineEnding {
        var lf = 0, crlf = 0, cr = 0
        var previousWasCR = false
        for scalar in text.unicodeScalars {
            switch scalar {
            case "\n":
                if previousWasCR { crlf += 1; cr -= 1 } else { lf += 1 }
                previousWasCR = false
            case "\r":
                cr += 1
                previousWasCR = true
            default:
                previousWasCR = false
            }
        }
        if lf >= crlf, lf >= cr { return .lf }
        return crlf >= cr ? .crlf : .cr
    }
}

public extension LineEnding {
    /// The name shown in the status bar and menus.
    var displayName: String {
        switch self {
        case .lf: "LF"
        case .crlf: "CRLF"
        case .cr: "CR"
        }
    }
}

public extension LineEnding {
    /// `text` with every line break ("\r\n", "\n" or "\r") made this one.
    func convert(_ text: String) -> String {
        var result = ""
        result.reserveCapacity(text.utf8.count)
        for character in text {
            if character == "\r\n" || character == "\n" || character == "\r" {
                result += characters
            } else {
                result.append(character)
            }
        }
        return result
    }
}
