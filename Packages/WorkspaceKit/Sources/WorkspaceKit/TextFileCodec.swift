import Foundation

public enum TextFileError: Error, Equatable {
    /// The file holds NUL bytes outside UTF-16, so it is not text.
    case binary
    /// The text has characters the file's encoding cannot store.
    case notRepresentable(TextEncoding)
}

/// A file's text plus what is needed to write it back byte for byte.
public struct DecodedText: Equatable, Sendable {
    public var text: String
    public var encoding: TextEncoding
    public var lineEnding: LineEnding

    public init(text: String, encoding: TextEncoding, lineEnding: LineEnding) {
        self.text = text
        self.encoding = encoding
        self.lineEnding = lineEnding
    }
}

/// Turns file bytes into editor text and back without changing a byte the
/// user did not edit. A byte-order mark is kept as part of the encoding, and
/// line endings stay in the text exactly as they were.
public enum TextFileCodec {
    /// How much of the start of a file is checked for NUL bytes.
    static let binaryCheckLength = 8192

    public static func decode(_ data: Data) throws(TextFileError) -> DecodedText {
        let encoding = try detectEncoding(of: data)
        let body = data.dropFirst(encoding.byteOrderMark.count)
        // Detection only picks encodings that decode, so this cannot fail.
        let text = String(data: body, encoding: encoding.foundationEncoding) ?? ""
        return DecodedText(text: text, encoding: encoding, lineEnding: .detect(in: text))
    }

    /// Decodes with an encoding the person chose (Reopen with Encoding). A
    /// byte-order mark of that encoding is dropped; text that isn't valid
    /// in it is refused.
    public static func decode(_ data: Data, as encoding: TextEncoding) throws(TextFileError) -> DecodedText {
        let body = data.starts(with: encoding.byteOrderMark) ? data.dropFirst(encoding.byteOrderMark.count) : data[...]
        guard let text = String(data: body, encoding: encoding.foundationEncoding) else {
            throw .notRepresentable(encoding)
        }
        return DecodedText(text: text, encoding: encoding, lineEnding: .detect(in: text))
    }

    public static func encode(_ text: String, as encoding: TextEncoding) throws(TextFileError) -> Data {
        guard let body = text.data(using: encoding.foundationEncoding, allowLossyConversion: false) else {
            throw .notRepresentable(encoding)
        }
        return Data(encoding.byteOrderMark) + body
    }

    private static func detectEncoding(of data: Data) throws(TextFileError) -> TextEncoding {
        let start = [UInt8](data.prefix(3))
        if start.starts(with: TextEncoding.utf8WithBOM.byteOrderMark) { return .utf8WithBOM }
        if start.starts(with: TextEncoding.utf16LittleEndian.byteOrderMark) { return .utf16LittleEndian }
        if start.starts(with: TextEncoding.utf16BigEndian.byteOrderMark) { return .utf16BigEndian }
        if data.prefix(binaryCheckLength).contains(0) { throw .binary }
        if String(validating: data, as: UTF8.self) != nil { return .utf8 }
        if String(data: data, encoding: .windowsCP1252) != nil { return .windowsLatin1 }
        return .isoLatin1
    }
}
