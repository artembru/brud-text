import Foundation

/// A block the slash menu inserts. Each one is plain Markdown text, so the
/// file stays an ordinary Markdown file. The list is fixed (no plugins).
public struct SlashCommand: Sendable, Equatable {
    public let title: String
    /// Extra words the filter matches, besides the title.
    public let keywords: [String]
    let snippet: Snippet

    enum Snippet: Sendable, Equatable {
        /// Text, and where the cursor lands, counted from the start of the text.
        case text(String, cursor: Int)
        case today
    }

    public static let all: [SlashCommand] = [
        SlashCommand(title: String(localized: "Heading 1"), keywords: ["h1", "title"], snippet: .text("# ", cursor: 2)),
        SlashCommand(title: String(localized: "Heading 2"), keywords: ["h2"], snippet: .text("## ", cursor: 3)),
        SlashCommand(title: String(localized: "Heading 3"), keywords: ["h3"], snippet: .text("### ", cursor: 4)),
        SlashCommand(
            title: String(localized: "Bullet list"),
            keywords: ["ul", "list"],
            snippet: .text("- ", cursor: 2)
        ),
        SlashCommand(
            title: String(localized: "Numbered list"),
            keywords: ["ol", "list"],
            snippet: .text("1. ", cursor: 3)
        ),
        SlashCommand(
            title: String(localized: "Task"),
            keywords: ["todo", "checkbox"],
            snippet: .text("- [ ] ", cursor: 6)
        ),
        SlashCommand(title: String(localized: "Quote"), keywords: ["blockquote"], snippet: .text("> ", cursor: 2)),
        SlashCommand(
            title: String(localized: "Code block"),
            keywords: ["fence"],
            snippet: .text("```\n\n```", cursor: 4)
        ),
        SlashCommand(
            title: String(localized: "Table"),
            keywords: ["grid"],
            snippet: .text("|  |  |\n| --- | --- |\n|  |  |", cursor: 2)
        ),
        SlashCommand(title: String(localized: "Divider"), keywords: ["hr", "rule"], snippet: .text("---\n", cursor: 4)),
        SlashCommand(title: String(localized: "Link"), keywords: ["url"], snippet: .text("[]()", cursor: 1)),
        SlashCommand(
            title: String(localized: "Image"),
            keywords: ["picture", "photo"],
            snippet: .text("![]()", cursor: 4)
        ),
        SlashCommand(title: String(localized: "Date"), keywords: ["today"], snippet: .today),
    ]

    /// Commands whose title or keywords start with, or whose title contains,
    /// the query; an empty query lists all.
    public static func matching(_ query: String) -> [SlashCommand] {
        let query = query.lowercased().trimmingCharacters(in: .whitespaces)
        guard !query.isEmpty else { return all }
        return all.filter { command in
            let words = command.title.lowercased().split(separator: " ").map(String.init) + command.keywords
            return words.contains { $0.hasPrefix(query) } || command.title.lowercased().contains(query)
        }
    }

    /// The text to insert and the cursor position within it.
    public func insertion(today: Date = Date()) -> (text: String, cursor: Int) {
        switch snippet {
        case let .text(text, cursor):
            return (text, cursor)
        case .today:
            // Local time zone: the default (UTC) gives tomorrow's date late in the evening.
            let date = today.formatted(Date.ISO8601FormatStyle(timeZone: .current).year().month().day())
            return (date, (date as NSString).length)
        }
    }
}
