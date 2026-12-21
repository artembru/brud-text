import AppKit
import ThemeKit

public extension NSAttributedString.Key {
    /// Marks Markdown markers that rich mode draws as nothing. A layout
    /// manager delegate turns these characters into null glyphs; the text
    /// itself never changes.
    static let markdownHidden = NSAttributedString.Key("BrudMarkdownHidden")
    /// A list marker ("-", "*", "+") drawn as a bullet.
    static let markdownBullet = NSAttributedString.Key("BrudMarkdownBullet")
    /// A task marker ("[ ]" or "[x]") drawn as a checkbox; the value is
    /// true when checked.
    static let markdownTask = NSAttributedString.Key("BrudMarkdownTask")
    /// Text inside a block quote, drawn with a bar beside it.
    static let markdownQuote = NSAttributedString.Key("BrudMarkdownQuote")
    /// An image's source as written ("diagram.png", "../img/a.png"); the
    /// editor draws the image below the line.
    static let markdownImage = NSAttributedString.Key("BrudMarkdownImage")
}

/// Turns rich-mode captures into presentation attributes on a text storage:
/// fonts, paragraph styles, colours and hidden markers. These attributes are
/// never saved (files are written from the plain string) and are set outside
/// the undo system.
@MainActor
public enum RichStyler {
    /// Restyles `range` of `storage`. Markers on the lines touched by
    /// `revealed` (the caret or selection) stay visible, so what is being
    /// edited is always shown as typed.
    /// `imageHeight` gives the height to reserve below a line for an image
    /// source, or nil when the image cannot be shown.
    public static func style(
        _ storage: NSTextStorage,
        range: NSRange,
        captures: [SyntaxCapture],
        theme: Theme,
        revealed: NSRange,
        imageHeight: (String) -> CGFloat? = { _ in nil }
    ) {
        guard range.length > 0 else { return }
        let text = storage.string as NSString
        let revealedLines = revealed.location == NSNotFound || revealed.location > text.length
            ? NSRange(location: NSNotFound, length: 0)
            : text.lineRange(for: revealed)
        storage.beginEditing()
        storage.setAttributes(baseAttributes(theme), range: range)
        let ranged = captures.map { (
            $0.name,
            NSIntersectionRange(NSRange(location: $0.location, length: $0.length), range)
        ) }
        .filter { $0.1.length > 0 }
        // Block fonts first, then inline traits on top, so **bold** in a
        // heading stays a heading size.
        for (name, part) in ranged { applyBlock(name, part, storage, theme) }
        for (name, part) in ranged { applyInline(name, part, storage, theme) }
        for (name, part) in ranged where name.hasPrefix("list.") || name.hasPrefix("task.") {
            applyList(name, part, storage, theme, onRevealedLine: overlaps(part, revealedLines))
        }
        applyTablesAndImages(ranged, storage, theme, revealedLines: revealedLines, imageHeight: imageHeight)
        hideMarkers(ranged, storage, revealedLines: revealedLines)
        storage.endEditing()
    }

    /// Source mode: one monospaced font and the text colour, nothing hidden.
    public static func clear(_ storage: NSTextStorage, range: NSRange, theme: Theme) {
        guard range.length > 0 else { return }
        storage.setAttributes([.font: theme.editorFont, .foregroundColor: theme.textColor], range: range)
    }

    private static func applyTablesAndImages(
        _ ranged: [(String, NSRange)],
        _ storage: NSTextStorage,
        _ theme: Theme,
        revealedLines: NSRange,
        imageHeight: (String) -> CGFloat?
    ) {
        // A table being edited shows as plain Markdown; others as aligned columns.
        for (name, part) in ranged where name == "table" {
            if overlaps(part, revealedLines) {
                storage.addAttribute(.font, value: theme.richCodeFont, range: part)
            } else {
                TableLayout.apply(table: part, in: storage, theme: theme)
            }
        }
        for (name, part) in ranged where name == "image.source" {
            reserveImage(source: part, storage, imageHeight: imageHeight)
        }
    }

    /// Hides markers off the revealed lines.
    private static func hideMarkers(_ ranged: [(String, NSRange)], _ storage: NSTextStorage, revealedLines: NSRange) {
        for (name, part) in ranged where name.hasSuffix(".marker") || name == "escape" {
            let marker = switch name {
            case "heading.marker": includingFollowingSpace(part, in: storage)
            case "escape": NSRange(location: part.location, length: 1) // the backslash only
            default: part
            }
            if revealedLines.location == NSNotFound || NSIntersectionRange(marker, revealedLines).length == 0 {
                storage.addAttribute(.markdownHidden, value: true, range: marker)
            }
        }
    }

    public static func baseAttributes(_ theme: Theme) -> [NSAttributedString.Key: Any] {
        let paragraph = NSMutableParagraphStyle()
        paragraph.lineSpacing = theme.richLineSpacing
        return [.font: theme.richBodyFont, .foregroundColor: theme.textColor, .paragraphStyle: paragraph]
    }

    private static func applyBlock(_ name: String, _ part: NSRange, _ storage: NSTextStorage, _ theme: Theme) {
        switch name {
        case let heading where heading.hasPrefix("heading."):
            guard let level = Int(heading.dropFirst("heading.".count)) else { return }
            storage.addAttribute(.font, value: theme.headingFont(level: level), range: part)
        case "codeblock":
            storage.addAttribute(.font, value: theme.richCodeFont, range: part)
            storage.addAttribute(.foregroundColor, value: theme.syntaxCodeColor, range: part)
        case "codeblock.fence", "rule", "heading.underline":
            storage.addAttribute(.foregroundColor, value: theme.syntaxMarkerColor, range: part)
        case "quote":
            let paragraph = NSMutableParagraphStyle()
            paragraph.lineSpacing = theme.richLineSpacing
            paragraph.firstLineHeadIndent = RichLayout.quoteIndent
            paragraph.headIndent = RichLayout.quoteIndent
            storage.addAttribute(.paragraphStyle, value: paragraph, range: part)
            storage.addAttribute(.foregroundColor, value: theme.syntaxCodeColor, range: part)
            storage.addAttribute(.markdownQuote, value: true, range: part)
        default:
            break
        }
    }

    private static func applyList(
        _ name: String,
        _ part: NSRange,
        _ storage: NSTextStorage,
        _ theme: Theme,
        onRevealedLine: Bool
    ) {
        switch name {
        case "list.item":
            hangIndent(item: part, storage, theme, bulletHidden: !onRevealedLine)
        case "list.bullet" where !onRevealedLine:
            if isTaskItem(bullet: part, storage) {
                // A task shows only its checkbox, as in note apps.
                storage.addAttribute(.markdownHidden, value: true, range: part)
            } else {
                // The marker is one character, possibly followed by spaces the grammar includes.
                storage.addAttribute(.markdownBullet, value: true, range: NSRange(location: part.location, length: 1))
            }
        case "list.number":
            storage.addAttribute(.foregroundColor, value: theme.syntaxMarkerColor, range: part)
        case "task.unchecked" where !onRevealedLine, "task.checked" where !onRevealedLine:
            storage.addAttribute(.markdownTask, value: name == "task.checked", range: part)
            storage.addAttribute(.foregroundColor, value: NSColor.clear, range: part)
        case "task.done":
            storage.addAttribute(.strikethroughStyle, value: NSUnderlineStyle.single.rawValue, range: part)
            storage.addAttribute(.foregroundColor, value: theme.syntaxMarkerColor, range: part)
        default:
            break
        }
    }

    /// Wrapped lines of a list item line up under its text, not its marker:
    /// the indent is the width of the line's prefix up to the text.
    private static func hangIndent(item: NSRange, _ storage: NSTextStorage, _ theme: Theme, bulletHidden: Bool) {
        let text = storage.string as NSString
        let firstLine = text.lineRange(for: NSRange(location: item.location, length: 0))
        let line = text.substring(with: firstLine) as NSString
        let contentStart = line.range(
            of: #"^\s*([-*+]|\d+[.)])\s+(\[[ xX]\]\s+)?"#,
            options: .regularExpression
        )
        guard contentStart.location != NSNotFound else { return }
        var prefix = line.substring(with: contentStart)
        if bulletHidden, prefix.contains("[") {
            // A task's bullet is hidden, so only its indentation and checkbox take space.
            prefix = prefix.replacingOccurrences(of: #"^(\s*)[-*+]\s+"#, with: "$1", options: .regularExpression)
        }
        let paragraph = NSMutableParagraphStyle()
        paragraph.lineSpacing = theme.richLineSpacing
        paragraph.headIndent = (prefix as NSString).size(withAttributes: [.font: theme.richBodyFont]).width
        storage.addAttribute(.paragraphStyle, value: paragraph, range: NSIntersectionRange(item, firstLine))
    }

    /// Marks the image and adds space below its line for the editor to draw in.
    private static func reserveImage(
        source: NSRange,
        _ storage: NSTextStorage,
        imageHeight: (String) -> CGFloat?
    ) {
        let text = storage.string as NSString
        let path = text.substring(with: source)
        guard let height = imageHeight(path) else { return }
        let line = text.lineRange(for: source)
        storage.addAttribute(.markdownImage, value: path, range: source)
        let paragraph = (storage.attribute(.paragraphStyle, at: line.location, effectiveRange: nil)
            as? NSParagraphStyle)?.mutableCopy() as? NSMutableParagraphStyle ?? NSMutableParagraphStyle()
        paragraph.paragraphSpacing = height + RichLayout.imageGap * 2
        storage.addAttribute(.paragraphStyle, value: paragraph, range: line)
    }

    private static func isTaskItem(bullet: NSRange, _ storage: NSTextStorage) -> Bool {
        let text = storage.string as NSString
        let rest = NSRange(location: bullet.upperBound, length: min(4, text.length - bullet.upperBound))
        return text.substring(with: rest).trimmingCharacters(in: .whitespaces).hasPrefix("[")
    }

    private static func overlaps(_ part: NSRange, _ lines: NSRange) -> Bool {
        lines.location != NSNotFound && NSIntersectionRange(part, lines).length > 0
    }

    private static func applyInline(_ name: String, _ part: NSRange, _ storage: NSTextStorage, _ theme: Theme) {
        switch name {
        case "strong": convertFonts(in: part, of: storage, toHave: .boldFontMask)
        case "emphasis": convertFonts(in: part, of: storage, toHave: .italicFontMask)
        case "strikethrough":
            storage.addAttribute(.strikethroughStyle, value: NSUnderlineStyle.single.rawValue, range: part)
        case "code":
            storage.addAttribute(.font, value: theme.richCodeFont, range: part)
            storage.addAttribute(.backgroundColor, value: theme.richCodeBackground, range: part)
        case "link.text":
            storage.addAttribute(.underlineStyle, value: NSUnderlineStyle.single.rawValue, range: part)
        default:
            break
        }
    }

    private static func convertFonts(in range: NSRange, of storage: NSTextStorage, toHave trait: NSFontTraitMask) {
        storage.enumerateAttribute(.font, in: range) { value, run, _ in
            guard let font = value as? NSFont else { return }
            storage.addAttribute(.font, value: NSFontManager.shared.convert(font, toHaveTrait: trait), range: run)
        }
    }

    /// "# Title" hides "# " so the heading starts at the margin.
    private static func includingFollowingSpace(_ marker: NSRange, in storage: NSTextStorage) -> NSRange {
        let text = storage.string as NSString
        guard marker.upperBound < text.length, text.character(at: marker.upperBound) == 0x20 else { return marker }
        return NSRange(location: marker.location, length: marker.length + 1)
    }
}

private enum RichLayout {
    static let quoteIndent: CGFloat = 16
    static let imageGap: CGFloat = 6
}
