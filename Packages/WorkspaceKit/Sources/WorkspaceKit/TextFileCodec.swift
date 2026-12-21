import Foundation

public enum TextFileError: Error, Equatable {
    /// The file is not valid UTF-8. Other encodings arrive with E1.
    case notUTF8
}

/// Turns file bytes into editor text and back without changing a byte the
/// user did not edit: a byte-order mark and line endings are kept as they are.
public enum TextFileCodec {
    public static func decode(_ data: Data) throws(TextFileError) -> String {
        guard let text = String(validating: data, as: UTF8.self) else {
            throw .notUTF8
        }
        return text
    }

    public static func encode(_ text: String) -> Data {
        Data(text.utf8)
    }
}
