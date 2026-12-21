import AppKit
import ThemeKit

/// How a highlight capture is drawn. The theme is monochrome, so source mode
/// only dims syntax: markers recede and code is set apart in a softer ink.
enum SyntaxStyle {
    case marker
    case code

    /// Maps tree-sitter capture names from the grammars' highlight queries.
    /// Captures not listed here (headings, emphasis, link text) keep the
    /// text colour.
    init?(captureName: String) {
        switch captureName {
        case "punctuation.special", "punctuation.delimiter", "string.escape", "text.uri":
            self = .marker
        case "text.literal":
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
