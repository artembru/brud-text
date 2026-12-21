import Foundation
import SwiftTreeSitter
import TreeSitterMarkdown
import TreeSitterMarkdownInline

/// Builds tree-sitter language configurations from the grammar packages and
/// their bundled query files.
enum GrammarLoader {
    enum LoadError: Error {
        case missingQuery(String)
    }

    /// Markdown is two grammars: blocks, then inline text injected into each
    /// block's inline ranges under the name "markdown_inline".
    static func markdown() throws -> (block: LanguageConfiguration, inline: LanguageConfiguration) {
        let block = try LanguageConfiguration(
            tree_sitter_markdown(),
            name: "markdown",
            queriesURL: queriesURL(bundleName: "TreeSitterMarkdown_TreeSitterMarkdown")
        )
        let inline = try LanguageConfiguration(
            tree_sitter_markdown_inline(),
            name: "markdown_inline",
            queriesURL: queriesURL(bundleName: "TreeSitterMarkdown_TreeSitterMarkdownInline")
        )
        return (block, inline)
    }

    private static func queriesURL(bundleName: String) throws -> URL {
        try GrammarQueries.url(bundleName: bundleName)
    }
}

/// Finds a grammar package's bundled query files (highlights.scm and so on).
public enum GrammarQueries {
    public enum LookupError: Error {
        case notFound(bundleName: String)
    }

    /// SwiftPM puts resource bundles in the app's Resources folder, and beside
    /// the test bundle that links this code when running `swift test`.
    public static func url(bundleName: String) throws -> URL {
        let bundles = [Bundle.main, Bundle(for: BundleToken.self)] + Bundle.allBundles
        let searchFolders = bundles.flatMap { bundle in
            [bundle.resourceURL, bundle.bundleURL.deletingLastPathComponent()].compactMap(\.self)
        }
        for folder in searchFolders {
            // Toolchains differ in where a resource bundle keeps its files
            // (Contents/Resources, or the bundle's top level); Bundle knows.
            let bundleURL = folder.appending(path: "\(bundleName).bundle")
            let resources = Bundle(url: bundleURL)?.resourceURL ?? bundleURL
            let queries = resources.appending(path: "queries")
            if FileManager.default.fileExists(atPath: queries.path) { return queries }
        }
        throw LookupError.notFound(bundleName: bundleName)
    }
}

/// Finds the bundle this code was loaded from.
private final class BundleToken {}
