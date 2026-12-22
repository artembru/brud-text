import AppKit
import ThemeKit

/// How a highlight capture is drawn. Markdown's own marks stay grey: markers
/// recede and code spans take a softer ink. Code is drawn by its role.
enum SyntaxStyle: Equatable, Sendable {
    case marker
    case code
    case syntax(SyntaxRole)

    /// Maps the Markdown grammar's capture names. Everything else (headings,
    /// text) keeps the text colour.
    init?(markdownCapture name: String) {
        switch name {
        case "text.literal": self = .code
        case "text.uri", "string.escape": self = .marker
        default:
            switch name.prefix(while: { $0 != "." }) {
            case "punctuation": self = .marker
            case "string": self = .code
            default: return nil
            }
        }
    }

    /// Maps a code grammar's capture names. The grammars use names of
    /// several conventions, so only the parts they agree on are read;
    /// `GrammarAdditions` names roles directly where that is not enough.
    init?(codeCapture name: String) {
        guard let role = SyntaxRole(captureName: name) else { return nil }
        self = .syntax(role)
    }

    /// nil keeps the colour around it.
    func color(in theme: Theme) -> NSColor? {
        switch self {
        case .marker: theme.syntaxMarkerColor
        case .code: theme.syntaxCodeColor
        case let .syntax(role): theme.color(for: role)
        }
    }
}

extension SyntaxRole {
    init?(captureName: String) {
        if captureName.hasPrefix(GrammarAdditions.rolePrefix) {
            self.init(rawValue: String(captureName.dropFirst(GrammarAdditions.rolePrefix.count)))
            return
        }
        switch captureName {
        case "string.escape": self = .escape
        case "variable.builtin": self = .call
        case "variable.parameter": self = .parameter
        default:
            guard let role = Self.byBaseName[String(captureName.prefix { $0 != "." })] else { return nil }
            self = role
        }
    }

    private static let byBaseName: [String: SyntaxRole] = [
        "keyword": .keyword, "operator": .operator, "tag": .tag, "function": .call,
        "type": .type, "constructor": .type, "string": .string, "text": .string,
        "number": .number, "float": .number, "boolean": .number, "constant": .number,
        "escape": .escape, "attribute": .attribute, "comment": .comment,
        "variable": .variable, "property": .variable, "embedded": .variable,
        "punctuation": .punctuation, "delimiter": .punctuation,
    ]
}
