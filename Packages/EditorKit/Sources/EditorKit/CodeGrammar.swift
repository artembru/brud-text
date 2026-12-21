import Foundation
import MarkdownKit
import SwiftTreeSitter
import TreeSitterBash
import TreeSitterCSS
import TreeSitterHTML
import TreeSitterJavaScript
import TreeSitterJSON
import TreeSitterPython
import TreeSitterSql
import TreeSitterSwift
import TreeSitterTOML
import TreeSitterTSX
import TreeSitterTypeScript
import TreeSitterYAML

/// The tree-sitter grammar and highlight query of each non-Markdown
/// language. Built on first use, so launch never pays for unused grammars,
/// and kept for the life of the process: a large grammar's query takes about
/// 100 ms to compile, which every document with that language used to pay.
@MainActor
enum CodeGrammar {
    enum LoadError: Error {
        case noGrammar(EditorLanguage)
        case noHighlights(EditorLanguage)
    }

    struct Configuration {
        let language: Language
        let highlights: Query
    }

    private static var compiled: [EditorLanguage: Configuration] = [:]

    static func configuration(for language: EditorLanguage) throws -> Configuration {
        if let cached = compiled[language] { return cached }
        let fresh = try compile(language)
        compiled[language] = fresh
        return fresh
    }

    private static func compile(_ language: EditorLanguage) throws -> Configuration {
        guard let (pointer, bundles) = source(for: language) else { throw LoadError.noGrammar(language) }
        let grammar = Language(pointer)
        // Some query files build on another grammar's (TypeScript extends
        // JavaScript), so the highlight files are joined in order.
        var highlights = Data()
        for bundle in bundles {
            let file = try GrammarQueries.url(bundleName: bundle).appending(path: "highlights.scm")
            try highlights.append(Data(contentsOf: file))
            highlights.append(Data("\n".utf8))
        }
        guard !highlights.isEmpty else { throw LoadError.noHighlights(language) }
        return try Configuration(language: grammar, highlights: Query(language: grammar, data: highlights))
    }

    private static let javaScriptQueries = "TreeSitterJavaScript_TreeSitterJavaScript"

    /// The grammar and the query bundles whose highlight files apply, in order.
    private static func source(for language: EditorLanguage) -> (OpaquePointer, [String])? {
        sources[language].map { ($0.grammar(), $0.queryBundles) }
    }

    private static let sources: [EditorLanguage: (grammar: @Sendable () -> OpaquePointer, queryBundles: [String])] = [
        .json: ({ tree_sitter_json() }, ["TreeSitterJSON_TreeSitterJSON"]),
        .html: ({ tree_sitter_html() }, ["TreeSitterHTML_TreeSitterHTML"]),
        .toml: ({ tree_sitter_toml() }, ["TreeSitterTOML_TreeSitterTOML"]),
        .css: ({ tree_sitter_css() }, ["TreeSitterCSS_TreeSitterCSS"]),
        .yaml: ({ tree_sitter_yaml() }, ["TreeSitterYAML_TreeSitterYAML"]),
        .javascript: ({ tree_sitter_javascript() }, [javaScriptQueries]),
        .typescript: ({ tree_sitter_typescript() }, [javaScriptQueries, "TreeSitterTypeScript_TreeSitterTypeScript"]),
        .tsx: ({ tree_sitter_tsx() }, [javaScriptQueries, "TreeSitterTypeScript_TreeSitterTSX"]),
        .python: ({ tree_sitter_python() }, ["TreeSitterPython_TreeSitterPython"]),
        .shell: ({ tree_sitter_bash() }, ["TreeSitterBash_TreeSitterBash"]),
        .swift: ({ tree_sitter_swift() }, ["TreeSitterSwift_TreeSitterSwift"]),
        .sql: ({ tree_sitter_sql() }, ["TreeSitterSql_TreeSitterSql"]),
    ]
}
