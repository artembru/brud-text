import AppKit
import ThemeKit

/// How a highlight capture is drawn. The theme is monochrome, so source mode
/// only dims syntax: markers recede and code is set apart in a softer ink.
enum SyntaxStyle: Sendable {
    case marker
    case code

    /// Maps tree-sitter capture names from the grammars' highlight queries
    /// onto the grey-only theme. Markdown markers, comments and punctuation
    /// recede; code, strings and literal values take the softer ink.
    /// Everything else (headings, keywords, names) keeps the text colour.
    init?(captureName: String) {
        let base = captureName.split(separator: ".").first.map(String.init) ?? captureName
        switch captureName {
        case "punctuation.special", "string.escape", "text.uri":
            self = .marker
            return
        case "text.literal":
            self = .code
            return
        default:
            break
        }
        switch base {
        case "comment", "punctuation", "operator", "delimiter", "tag":
            self = .marker
        case "string", "number", "float", "boolean", "constant", "character", "escape", "attribute":
            self = .code
        default:
            return nil
        }
    }

    func color(in theme: Theme) -> NSColor {
        switch self {
        case .marker: theme.syntaxMarkerColor
        case .code: theme.syntaxCodeColor
        }
    }
}
