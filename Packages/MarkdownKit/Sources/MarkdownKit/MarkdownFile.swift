/// Recognises Markdown files. Rich mode (Phase 3) is offered only for these.
public enum MarkdownFile {
    public static let fileExtensions: Set<String> = ["md", "markdown", "mdown", "mkd"]

    public static func isMarkdown(fileExtension: String) -> Bool {
        fileExtensions.contains(fileExtension.lowercased())
    }
}
