import Foundation

/// How a file's bytes map to text. Kept with the document so it saves back in
/// the encoding it was opened in.
public enum TextEncoding: Equatable, Sendable {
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

    /// A name for messages, as the system names these encodings.
    public var displayName: String {
        String.localizedName(of: foundationEncoding)
    }
}
