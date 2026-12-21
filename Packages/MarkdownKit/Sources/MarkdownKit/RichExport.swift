import AppKit
import ThemeKit

/// A Markdown text as a self-contained rich document for export (PDF, Word,
/// RTF, HTML): styled like rich mode, with the markers that rich mode only
/// hides actually removed, bullets and checkboxes as characters, pipe tables
/// as real tables, and colours fixed for paper.
@MainActor
public enum RichExport {
    public static func document(fromMarkdown markdown: String, theme: Theme) throws -> NSAttributedString {
        let storage = NSTextStorage(string: markdown)
        let tree = try MarkdownSyntaxTree()
        tree.load(markdown)
        let all = NSRange(location: 0, length: storage.length)
        let captures = tree.captures(.richElements, in: all, text: markdown)
        RichStyler.style(
            storage,
            range: all,
            captures: captures,
            theme: theme,
            revealed: NSRange(location: NSNotFound, length: 0)
        )
        hideFenceLines(captures, in: storage)
        return finished(storage, textColor: theme.textColor)
    }

    /// Rich mode shows code fences dimmed; a printed page leaves them out.
    private static func hideFenceLines(_ captures: [SyntaxCapture], in storage: NSTextStorage) {
        let text = storage.string as NSString
        for capture in captures where capture.name == "codeblock.fence" {
            let line = text.lineRange(for: NSRange(location: capture.location, length: capture.length))
            storage.addAttribute(.markdownHidden, value: true, range: line)
        }
    }

    static func finished(_ styled: NSAttributedString, textColor: NSColor) -> NSAttributedString {
        let document = NSMutableAttributedString(attributedString: styled)
        ExportTables.convert(document) { replacingMarkers(in: $0, textColor: textColor) }
        return printable(replacingMarkers(in: document, textColor: textColor))
    }

    /// Applies what rich mode only draws as edits to the text itself, back to
    /// front so earlier offsets stay valid, then drops the private attributes.
    static func replacingMarkers(in styled: NSAttributedString, textColor: NSColor) -> NSAttributedString {
        let document = NSMutableAttributedString(attributedString: styled)
        var edits: [MarkerEdit] = []
        document.enumerateAttributes(in: NSRange(location: 0, length: document.length)) { attributes, range, _ in
            if attributes[.markdownHidden] != nil {
                edits.append(MarkerEdit(range: range, replacement: ""))
            } else if attributes[.markdownTableTab] != nil {
                edits.append(MarkerEdit(range: range, replacement: String(repeating: "\t", count: range.length)))
            } else if attributes[.markdownBullet] != nil {
                edits.append(MarkerEdit(range: range, replacement: String(repeating: "•", count: range.length)))
            } else if let isChecked = attributes[.markdownTask] as? Bool {
                // Rich mode draws the box itself over clear text.
                edits.append(MarkerEdit(range: range, replacement: isChecked ? "☑" : "☐", color: textColor))
            }
        }
        for edit in edits.reversed() {
            var keep = document.attributes(at: edit.range.location, effectiveRange: nil)
            if let color = edit.color { keep[.foregroundColor] = color }
            document.replaceCharacters(
                in: edit.range,
                with: NSAttributedString(string: edit.replacement, attributes: keep)
            )
        }
        let length = NSRange(location: 0, length: document.length)
        for key in [NSAttributedString.Key.markdownHidden, .markdownTableTab, .markdownBullet, .markdownTask,
                    .markdownQuote, .markdownImage, .markdownTableRule]
        {
            document.removeAttribute(key, range: length)
        }
        return document
    }

    /// Colours resolved in the light appearance: a page is read on white
    /// paper whatever the screen shows.
    public static func printable(_ text: NSAttributedString) -> NSAttributedString {
        let document = NSMutableAttributedString(attributedString: text)
        let all = NSRange(location: 0, length: document.length)
        guard let light = NSAppearance(named: .aqua) else { return document }
        light.performAsCurrentDrawingAppearance {
            for key in [NSAttributedString.Key.foregroundColor, .backgroundColor] {
                document.enumerateAttribute(key, in: all) { value, range, _ in
                    guard let color = value as? NSColor, let fixed = color.usingColorSpace(.sRGB) else { return }
                    document.addAttribute(key, value: fixed, range: range)
                }
            }
        }
        return document
    }
}

private struct MarkerEdit {
    let range: NSRange
    let replacement: String
    var color: NSColor?
}
