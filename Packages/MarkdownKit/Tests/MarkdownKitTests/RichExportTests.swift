import AppKit
@testable import MarkdownKit
import Testing
import ThemeKit

@MainActor
struct RichExportTests {
    @Test func markersAreRemovedAndListsBecomeCharacters() throws {
        let markdown = "# Title\n\nSome **bold** and [a link](https://x.y).\n\n- one\n- [x] done\n- [ ] open\n"
        let document = try RichExport.document(fromMarkdown: markdown, theme: .standard())
        let text = document.string
        #expect(text.hasPrefix("Title\n"))
        #expect(text.contains("Some bold and a link."))
        #expect(text.contains("• one"))
        #expect(text.contains("☑ done"))
        #expect(text.contains("☐ open"))
        #expect(!text.contains("**"))
        #expect(!text.contains("https://x.y"))
        let boldStart = (text as NSString).range(of: "bold").location
        let bold = document.attribute(.font, at: boldStart, effectiveRange: nil) as? NSFont
        #expect(bold?.fontDescriptor.symbolicTraits.contains(.bold) == true)
    }

    @Test func tablesBecomeRealTables() throws {
        let markdown = "Intro\n\n| A | **B** |\n| - | - |\n| 1 | 2 |\n\nAfter\n"
        let document = try RichExport.document(fromMarkdown: markdown, theme: .standard())
        #expect(document.string == "Intro\n\nA\nB\n1\n2\n\nAfter\n")
        let cellB = (document.string as NSString).range(of: "B").location
        let style = document.attribute(.paragraphStyle, at: cellB, effectiveRange: nil) as? NSParagraphStyle
        let block = try #require(style?.textBlocks.first as? NSTextTableBlock)
        #expect(block.startingRow == 0)
        #expect(block.startingColumn == 1)
        #expect(block.table.numberOfColumns == 2)
        let after = (document.string as NSString).range(of: "After").location
        let afterStyle = document.attribute(.paragraphStyle, at: after, effectiveRange: nil) as? NSParagraphStyle
        #expect(afterStyle?.textBlocks.isEmpty != false)
    }

    @Test func codeFencesAreLeftOut() throws {
        let document = try RichExport.document(fromMarkdown: "```swift\nlet x = 1\n```\n\nEnd\n", theme: .standard())
        #expect(document.string == "let x = 1\n\nEnd\n")
    }

    @Test func checkboxesAreVisible() throws {
        let document = try RichExport.document(fromMarkdown: "- [ ] open\n", theme: .standard())
        let box = (document.string as NSString).range(of: "☐").location
        let color = document.attribute(.foregroundColor, at: box, effectiveRange: nil) as? NSColor
        #expect((color?.alphaComponent ?? 0) > 0.5)
    }

    @Test func noPrivateAttributesLeak() throws {
        let document = try RichExport.document(fromMarkdown: "> quote\n\n- item\n", theme: .standard())
        var leaked = false
        document.enumerateAttributes(in: NSRange(location: 0, length: document.length)) { attributes, _, _ in
            leaked = leaked || attributes.keys.contains { $0.rawValue.hasPrefix("BrudMarkdown") }
        }
        #expect(!leaked)
    }
}
