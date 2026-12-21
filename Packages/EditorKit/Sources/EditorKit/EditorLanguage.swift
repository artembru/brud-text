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
    case sql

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
        "sql": .sql, "psql": .sql, "mysql": .sql,
    ]

    private static let byFileName: [String: EditorLanguage] = [
        "cargo.lock": .toml, "pipfile": .toml, "poetry.lock": .toml,
        ".prettierrc": .json, ".eslintrc": .json,
        ".bashrc": .shell, ".bash_profile": .shell, ".zshrc": .shell, ".zprofile": .shell, ".profile": .shell,
    ]
}
