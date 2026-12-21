import AppKit
@testable import MarkdownKit
import Testing
import ThemeKit

@MainActor
struct RichStylerTests {
    private func styled(_ text: String, revealed: NSRange = NSRange(location: NSNotFound, length: 0))
        throws -> NSTextStorage
    {
        let storage = NSTextStorage(string: text)
        let tree = try MarkdownSyntaxTree()
        tree.load(text)
        let all = NSRange(location: 0, length: storage.length)
        RichStyler.style(
            storage,
            range: all,
            captures: tree.captures(.richElements, in: all, text: text),
            theme: .standard(),
            revealed: revealed
        )
        return storage
    }

    private func isHidden(_ storage: NSTextStorage, _ offset: Int) -> Bool {
        storage.attribute(.markdownHidden, at: offset, effectiveRange: nil) as? Bool == true
    }

    private func font(_ storage: NSTextStorage, _ offset: Int) -> NSFont? {
        storage.attribute(.font, at: offset, effectiveRange: nil) as? NSFont
    }

    @Test func headingMarkerAndSpaceAreHiddenAndTheTitleIsLarge() throws {
        let storage = try styled("## Title\n\nBody\n")
        #expect(isHidden(storage, 0) && isHidden(storage, 1) && isHidden(storage, 2))
        #expect(!isHidden(storage, 3))
        #expect((font(storage, 3)?.pointSize ?? 0) > (font(storage, 11)?.pointSize ?? 0))
    }

    @Test func markersOnTheRevealedLineStayVisible() throws {
        let storage = try styled("## Title\n\nSome *it*\n", revealed: NSRange(location: 4, length: 0))
        #expect(!isHidden(storage, 0)) // caret is on the heading line
        let star = ("## Title\n\nSome *it*\n" as NSString).range(of: "*").location
        #expect(isHidden(storage, star))
    }

    @Test func emphasisStrongAndCodeGetTheirFonts() throws {
        let text = "a *it* **bold** `code`\n"
        let storage = try styled(text)
        let offset = { (text as NSString).range(of: $0).location }
        #expect(font(storage, offset("it"))?.fontDescriptor.symbolicTraits.contains(.italic) == true)
        #expect(font(storage, offset("bold"))?.fontDescriptor.symbolicTraits.contains(.bold) == true)
        #expect(font(storage, offset("code"))?.isFixedPitch == true)
        #expect(isHidden(storage, offset("`")))
        #expect(!isHidden(storage, offset("code")))
    }

    @Test func linkShowsItsTextAndHidesTheURL() throws {
        let text = "see [docs](https://example.com) now\n"
        let storage = try styled(text)
        let offset = { (text as NSString).range(of: $0).location }
        #expect(!isHidden(storage, offset("docs")))
        #expect(isHidden(storage, offset("[")))
        #expect(isHidden(storage, offset("https")))
        #expect(storage.attribute(.underlineStyle, at: offset("docs"), effectiveRange: nil) != nil)
    }

    @Test func setextHeadingsAndEscapes() throws {
        let text = "Title\n=====\n\nan \\*escaped\\* star\n"
        let storage = try styled(text)
        let backslash = (text as NSString).range(of: "\\").location
        #expect((font(storage, 0)?.pointSize ?? 0) > ThemeDefaults.richBodyFontSize)
        #expect(isHidden(storage, backslash))
        #expect(!isHidden(storage, backslash + 1)) // the star itself shows
    }

    @Test func listsGetBulletsCheckboxesAndHangingIndents() throws {
        let text = "intro\n\n- item\n- [ ] open\n- [x] done\n"
        let storage = try styled(text)
        let offset = { (text as NSString).range(of: $0).location }
        #expect(storage.attribute(.markdownBullet, at: offset("- item"), effectiveRange: nil) != nil)
        #expect(storage.attribute(.markdownTask, at: offset("[ ]"), effectiveRange: nil) as? Bool == false)
        #expect(isHidden(storage, offset("- [ ]"))) // tasks show the checkbox, not a bullet
        #expect(storage.attribute(.markdownTask, at: offset("[x]"), effectiveRange: nil) as? Bool == true)
        #expect(storage.attribute(.strikethroughStyle, at: offset("done"), effectiveRange: nil) != nil)
        let paragraph = storage.attribute(.paragraphStyle, at: offset("item"), effectiveRange: nil) as? NSParagraphStyle
        #expect((paragraph?.headIndent ?? 0) > 0)
    }

    @Test func listMarkersShowAsTypedOnTheRevealedLine() throws {
        let text = "- [ ] open\n"
        let storage = try styled(text, revealed: NSRange(location: 3, length: 0))
        #expect(storage.attribute(.markdownBullet, at: 0, effectiveRange: nil) == nil)
        #expect(storage.attribute(.markdownTask, at: 2, effectiveRange: nil) == nil)
    }

    @Test func imagesReserveSpaceAndHideTheirMarkup() throws {
        let text = "intro\n\n![a diagram](images/d.png)\n"
        let storage = NSTextStorage(string: text)
        let tree = try MarkdownSyntaxTree()
        tree.load(text)
        let all = NSRange(location: 0, length: storage.length)
        RichStyler.style(
            storage, range: all, captures: tree.captures(.richElements, in: all, text: text),
            theme: .standard(), revealed: NSRange(location: 0, length: 0),
            imageHeight: { $0 == "images/d.png" ? 120 : nil }
        )
        let offset = { (text as NSString).range(of: $0).location }
        #expect(storage
            .attribute(.markdownImage, at: offset("images"), effectiveRange: nil) as? String == "images/d.png")
        #expect(isHidden(storage, offset("![")) && isHidden(storage, offset("images")))
        #expect(!isHidden(storage, offset("a diagram")))
        let paragraph = storage.attribute(
            .paragraphStyle,
            at: offset("a diagram"),
            effectiveRange: nil
        ) as? NSParagraphStyle
        #expect((paragraph?.paragraphSpacing ?? 0) >= 120)
    }

    @Test func stylingNeverChangesTheCharacters() throws {
        let text = "# A\n\n> q **b** [l](u)\n\n```\nx\n```\n"
        #expect(try styled(text).string == text)
    }

    @Test func clearReturnsToSourceStyle() throws {
        let storage = try styled("# A\n")
        RichStyler.clear(storage, range: NSRange(location: 0, length: storage.length), theme: .standard())
        #expect(!isHidden(storage, 0))
        #expect(font(storage, 2)?.isFixedPitch == true)
    }
}

@MainActor
struct MarkdownPreviewTests {
    @Test func rendersRichTextWithTaskCheckboxes() throws {
        let rendering = try MarkdownPreview.render("# Title\n\n- [ ] task\n", theme: .standard())
        let text = rendering.text
        #expect(text.string == "# Title\n\n- [ ] task\n")
        #expect(text.attribute(.markdownHidden, at: 0, effectiveRange: nil) != nil)
        let marker = (text.string as NSString).range(of: "[ ]").location
        #expect(text.attribute(.markdownTask, at: marker, effectiveRange: nil) as? Bool == false)
        #expect(!rendering.isTruncated)
    }

    @Test func longTextsAreCut() throws {
        let long = String(repeating: "word ", count: MarkdownPreview.characterLimit / 4)
        let rendering = try MarkdownPreview.render(long, theme: .standard())
        #expect(rendering.isTruncated)
        #expect(rendering.text.length <= MarkdownPreview.characterLimit + 1)
    }
}

@MainActor
struct TableLayoutTests {
    private let table = "| Name | Value |\n| :--- | ----: |\n| a | 1 |\n"

    private func styled(revealed: NSRange) throws -> NSTextStorage {
        let storage = NSTextStorage(string: table)
        let tree = try MarkdownSyntaxTree()
        tree.load(table)
        let all = NSRange(location: 0, length: storage.length)
        RichStyler.style(
            storage,
            range: all,
            captures: tree.captures(.richElements, in: all, text: table),
            theme: .standard(),
            revealed: revealed
        )
        return storage
    }

    @Test func tablesBecomeAlignedColumnsWithoutChangingText() throws {
        let storage = try styled(revealed: NSRange(location: NSNotFound, length: 0))
        let text = table as NSString
        let interiorPipe = text.range(of: " | ").location + 1
        #expect(storage.attribute(.markdownTableTab, at: interiorPipe, effectiveRange: nil) != nil)
        #expect(storage.attribute(.markdownHidden, at: 0, effectiveRange: nil) != nil) // leading pipe
        let delimiter = text.range(of: ":---").location
        #expect(storage.attribute(.markdownTableRule, at: delimiter, effectiveRange: nil) != nil)
        let paragraph = storage.attribute(.paragraphStyle, at: 2, effectiveRange: nil) as? NSParagraphStyle
        #expect(paragraph?.tabStops.last?.alignment == .right)
        let header = storage.attribute(.font, at: 2, effectiveRange: nil) as? NSFont
        #expect(header?.fontDescriptor.symbolicTraits.contains(.bold) == true)
        #expect(storage.string == table)
    }

    @Test func aTableBeingEditedShowsAsPlainMarkdown() throws {
        let storage = try styled(revealed: NSRange(location: 3, length: 0))
        let interiorPipe = (table as NSString).range(of: " | ").location + 1
        #expect(storage.attribute(.markdownTableTab, at: interiorPipe, effectiveRange: nil) == nil)
        #expect((storage.attribute(.font, at: 2, effectiveRange: nil) as? NSFont)?.isFixedPitch == true)
    }
}
