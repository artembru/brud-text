import AppKit
import ThemeKit

public extension NSAttributedString.Key {
    /// Marks Markdown markers that rich mode draws as nothing. A layout
    /// manager delegate turns these characters into null glyphs; the text
    /// itself never changes.
    static let markdownHidden = NSAttributedString.Key("BrudMarkdownHidden")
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
    public static func style(
        _ storage: NSTextStorage,
        range: NSRange,
        captures: [SyntaxCapture],
        theme: Theme,
        revealed: NSRange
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
        storage.endEditing()
    }

    /// Source mode: one monospaced font and the text colour, nothing hidden.
    public static func clear(_ storage: NSTextStorage, range: NSRange, theme: Theme) {
        guard range.length > 0 else { return }
        storage.setAttributes([.font: theme.editorFont, .foregroundColor: theme.textColor], range: range)
    }

    public static func baseAttributes(_ theme: Theme) -> [NSAttributedString.Key: Any] {
        let paragraph = NSMutableParagraphStyle()
        paragraph.lineSpacing = ThemeDefaults.richLineSpacing
        return [.font: theme.richBodyFont, .foregroundColor: theme.textColor, .paragraphStyle: paragraph]
    }

    private static func applyBlock(_ name: String, _ part: NSRange, _ storage: NSTextStorage, _ theme: Theme) {
        switch name {
        case let heading where heading.hasPrefix("heading."):
            guard let level = Int(heading.dropFirst("heading.".count)) else { return }
            storage.addAttribute(.font, value: theme.headingFont(level: level), range: part)
        case "codeblock", "table":
            storage.addAttribute(.font, value: theme.richCodeFont, range: part)
            storage.addAttribute(.foregroundColor, value: theme.syntaxCodeColor, range: part)
        case "codeblock.fence", "rule", "heading.underline":
            storage.addAttribute(.foregroundColor, value: theme.syntaxMarkerColor, range: part)
        case "quote":
            let paragraph = NSMutableParagraphStyle()
            paragraph.lineSpacing = ThemeDefaults.richLineSpacing
            paragraph.firstLineHeadIndent = RichLayout.quoteIndent
            paragraph.headIndent = RichLayout.quoteIndent
            storage.addAttribute(.paragraphStyle, value: paragraph, range: part)
            storage.addAttribute(.foregroundColor, value: theme.syntaxCodeColor, range: part)
        default:
            break
        }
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
}
