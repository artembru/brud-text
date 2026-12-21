import Foundation

/// File errors shown to the user in the standard document alert.
enum DocumentError: LocalizedError {
    case notText(fileName: String)
    case notRepresentable(encodingName: String)
    case notReadableAs(encodingName: String)

    var errorDescription: String? {
        switch self {
        case let .notText(fileName):
            String(localized: "“\(fileName)” can’t be opened because it isn’t a text file.")
        case let .notRepresentable(encodingName):
            String(localized: "The document can’t be saved in \(encodingName).")
        case let .notReadableAs(encodingName):
            String(localized: "The file can’t be read as \(encodingName).")
        }
    }

    var recoverySuggestion: String? {
        switch self {
        case .notText:
            String(localized: "Brud Text opens plain text and Markdown files.")
        case .notRepresentable:
            String(
                localized: "Choose File ▸ Save with Encoding ▸ UTF-8, or remove what this encoding can’t store."
            )
        case .notReadableAs:
            String(localized: "Choose another encoding. The file itself was not changed.")
        }
    }
}
