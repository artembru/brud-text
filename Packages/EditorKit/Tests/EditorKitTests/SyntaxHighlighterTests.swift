import AppKit
@testable import EditorKit
import Testing
import ThemeKit

@MainActor
struct SyntaxHighlighterTests {
    private func makeEngine(_ text: String) throws -> (TextViewEngine, NSTextView) {
        let engine = TextViewEngine(theme: .standard())
        engine.text = text
        engine.language = .markdown
        let scrollView = try #require(engine.view as? NSScrollView)
        return try (engine, #require(scrollView.documentView as? NSTextView))
    }

    /// The highlight colour at `offset`, resolved in the light appearance so
    /// two dynamic colours can be compared by value.
    private func color(at offset: Int, in view: NSTextView) -> NSColor? {
        let dynamic = view.layoutManager?.temporaryAttribute(
            .foregroundColor,
            atCharacterIndex: offset,
            effectiveRange: nil
        ) as? NSColor
        return dynamic.map(resolved)
    }

    private func resolved(_ color: NSColor) -> NSColor {
        var result = color
        NSAppearance(named: .aqua)?.performAsCurrentDrawingAppearance {
            result = color.usingColorSpace(.sRGB) ?? color
        }
        return result
    }

    @Test func marksAndCodeGetTheirColours() throws {
        let theme = Theme.standard()
        let (engine, view) = try makeEngine("# Title\n\nSome `code` here.\n")
        try #require(engine.isHighlighting)
        engine.highlightVisibleTextForTesting(wholeDocument: true)

        #expect(color(at: 0, in: view) == resolved(theme.syntaxMarkerColor)) // "#"
        #expect(color(at: 3, in: view) == nil) // "Title" keeps the text colour
        #expect(color(at: 16, in: view) == resolved(theme.syntaxCodeColor)) // "code"
        #expect(color(at: 10, in: view) == nil) // "Some"
    }

    @Test func offsetsAreRightAfterEmoji() throws {
        let theme = Theme.standard()
        let text = "🙂 é `x`\n" // emoji is two UTF-16 units, é is one
        let (engine, view) = try makeEngine(text)
        engine.highlightVisibleTextForTesting(wholeDocument: true)
        let codeOffset = (text as NSString).range(of: "x").location

        #expect(color(at: codeOffset, in: view) == resolved(theme.syntaxCodeColor))
        #expect(color(at: codeOffset - 2, in: view) == nil) // the space before the code span
    }

    @Test func coloursNeverEnterTheText() throws {
        let (engine, view) = try makeEngine("# Title\n")
        engine.highlightVisibleTextForTesting(wholeDocument: true)
        let stored = view.textStorage?.attribute(.foregroundColor, at: 0, effectiveRange: nil) as? NSColor
        #expect(stored.map(resolved) != resolved(Theme.standard().syntaxMarkerColor))
        #expect(engine.text == "# Title\n")
    }

    /// After many edits the incremental tree must style text exactly like a
    /// fresh parse of the same text.
    @Test func incrementalParsingMatchesAFreshParse() throws {
        let fixture = """
        # Head\n\n- item `a`\n- [ ] task\n\n> quote **b**\n\n```\ncode\n```\n
        """
        let (engine, view) = try makeEngine(fixture)
        var generator = SeededGenerator(seed: 7)
        let pieces = ["#", " ", "`", "*", "\n", "- ", "x", "```\n", "> "]
        for _ in 0 ..< 300 {
            let length = (view.string as NSString).length
            let location = Int.random(in: 0 ... length, using: &generator)
            let removal = Int.random(in: 0 ... min(3, length - location), using: &generator)
            view.insertText(
                pieces.randomElement(using: &generator) ?? "",
                replacementRange: NSRange(location: location, length: removal)
            )
        }
        let (fresh, _) = try makeEngine(view.string)
        #expect(!fresh.styledCapturesForTesting().isEmpty)
        #expect(engine.styledCapturesForTesting() == fresh.styledCapturesForTesting())
    }

    @Test func plainTextAndHugeFilesAreNotHighlighted() {
        let engine = TextViewEngine(theme: .standard())
        engine.text = "# Title\n"
        #expect(!engine.isHighlighting)
        engine.text = String(repeating: "x", count: EditorLayout.highlightingLimit + 1)
        engine.language = .markdown
        #expect(!engine.isHighlighting)
    }
}
