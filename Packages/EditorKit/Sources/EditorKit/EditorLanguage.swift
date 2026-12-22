/// The language the editor highlights. Markdown also has rich mode.
public enum EditorLanguage: String, Sendable, Equatable, CaseIterable {
    case plainText
    case markdown
    case json
    case html
    case toml
    case css
    case yaml
    case javascript
    case typescript
    case tsx
    case python
    case shell
    case swift
    case latex

    /// The language a Markdown code fence names ("swift", "py", "sh"), if
    /// any is highlighted.
    public init?(fenceName: String) {
        let name = fenceName.lowercased()
        let language = Self.byFenceName[name] ?? Self.byExtension[name]
        guard let language, language != .plainText else { return nil }
        self = language
    }

    private static let byFenceName: [String: EditorLanguage] = [
        "javascript": .javascript, "typescript": .typescript, "python": .python,
        "shell": .shell, "bash": .shell, "zsh": .shell, "console": .shell, "markdown": .markdown,
        "latex": .latex,
    ]

    /// Picks the language from a file name: exact names first, then the
    /// extension. Unknown files are plain text.
    public init(fileName: String) {
        let lowercased = fileName.lowercased()
        if let byName = Self.byFileName[lowercased] {
            self = byName
            return
        }
        let fileExtension = lowercased.split(separator: ".").last.map(String.init) ?? ""
        self = Self.byExtension[fileExtension] ?? .plainText
    }

    private static let byExtension: [String: EditorLanguage] = [
        "md": .markdown, "markdown": .markdown, "mdown": .markdown, "mkd": .markdown,
        "json": .json, "jsonc": .json, "geojson": .json,
        "html": .html, "htm": .html, "xhtml": .html,
        "toml": .toml,
        "css": .css,
        "yaml": .yaml, "yml": .yaml,
        "js": .javascript, "mjs": .javascript, "cjs": .javascript, "jsx": .javascript,
        "ts": .typescript, "mts": .typescript, "cts": .typescript, "tsx": .tsx,
        "py": .python, "pyi": .python, "pyw": .python,
        "sh": .shell, "bash": .shell, "zsh": .shell, "command": .shell,
        "swift": .swift,
        "tex": .latex, "ltx": .latex, "sty": .latex, "cls": .latex,
    ]

    private static let byFileName: [String: EditorLanguage] = [
        "cargo.lock": .toml, "pipfile": .toml, "poetry.lock": .toml,
        ".prettierrc": .json, ".eslintrc": .json,
        ".bashrc": .shell, ".bash_profile": .shell, ".zshrc": .shell, ".zprofile": .shell, ".profile": .shell,
    ]
}

public extension EditorLanguage {
    /// The name shown in the status bar and menus.
    var displayName: String {
        switch self {
        case .plainText: String(localized: "Plain Text")
        case .markdown: "Markdown"
        case .json: "JSON"
        case .html: "HTML"
        case .toml: "TOML"
        case .css: "CSS"
        case .yaml: "YAML"
        case .javascript: "JavaScript"
        case .typescript: "TypeScript"
        case .tsx: "TSX"
        case .python: "Python"
        case .shell: String(localized: "Shell")
        case .swift: "Swift"
        case .latex: "LaTeX"
        }
    }
}

public extension EditorLanguage {
    /// How a line is commented out; nil where the format has no comments.
    var commentSyntax: CommentSyntax? {
        switch self {
        case .javascript, .typescript, .tsx, .swift: CommentSyntax(prefix: "//")
        case .python, .shell, .yaml, .toml: CommentSyntax(prefix: "#")
        case .latex: CommentSyntax(prefix: "%")
        case .css: CommentSyntax(prefix: "/*", suffix: "*/")
        case .html, .markdown: CommentSyntax(prefix: "<!--", suffix: "-->")
        case .json, .plainText: nil
        }
    }
}
