import Foundation

/// File errors shown to the user in the standard document alert.
enum DocumentError: LocalizedError {
    case unreadable(fileName: String)

    var errorDescription: String? {
        switch self {
        case let .unreadable(fileName):
            String(localized: "“\(fileName)” can’t be opened because it isn’t UTF-8 text.")
        }
    }

    var recoverySuggestion: String? {
        String(localized: "Other text encodings are not supported yet.")
    }
}
