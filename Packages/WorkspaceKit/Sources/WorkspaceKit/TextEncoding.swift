import Foundation

/// How a file's bytes map to text. Kept with the document so it saves back in
/// the encoding it was opened in.
public enum TextEncoding: Equatable, Sendable, CaseIterable {
    case utf8
    /// UTF-8 starting with the byte-order mark EF BB BF.
    case utf8WithBOM
    case utf16LittleEndian
    case utf16BigEndian
    /// Windows code page 1252, the usual encoding of older Western text files.
    case windowsLatin1
    /// ISO 8859-1. Every byte is a character, so it is the last resort.
    case isoLatin1

    var byteOrderMark: [UInt8] {
        switch self {
        case .utf8WithBOM: [0xEF, 0xBB, 0xBF]
        case .utf16LittleEndian: [0xFF, 0xFE]
        case .utf16BigEndian: [0xFE, 0xFF]
        case .utf8, .windowsLatin1, .isoLatin1: []
        }
    }

    var foundationEncoding: String.Encoding {
        switch self {
        case .utf8, .utf8WithBOM: .utf8
        case .utf16LittleEndian: .utf16LittleEndian
        case .utf16BigEndian: .utf16BigEndian
        case .windowsLatin1: .windowsCP1252
        case .isoLatin1: .isoLatin1
        }
    }
}

public extension TextEncoding {
    /// The name shown in the status bar, menus and messages; the BOM is
    /// named, since it is part of what Brud Text keeps.
    var displayName: String {
        switch self {
        case .utf8: "UTF-8"
        case .utf8WithBOM: String(localized: "UTF-8 with BOM")
        case .utf16LittleEndian: "UTF-16 LE"
        case .utf16BigEndian: "UTF-16 BE"
        case .windowsLatin1: String(localized: "Western (Windows 1252)")
        case .isoLatin1: String(localized: "Western (ISO Latin 1)")
        }
    }
}
