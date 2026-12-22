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
        let scrollView = engine.scrollView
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

    /// Lines cut off by the top or bottom edge need colours too, after a jump
    /// to any offset and after the window grows.
    @Test(arguments: [0, 3, 8, 13], [0, 7, 90])
    func everyVisibleLineIsColoured(scrollOffset: CGFloat, growth: CGFloat) async throws {
        let (engine, view) = try makeEngine(String(repeating: "`code`\n", count: 400))
        let window = NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: 400, height: 200),
            styleMask: [.titled, .resizable], backing: .buffered, defer: false
        )
        window.contentView = engine.view
        engine.view.layoutSubtreeIfNeeded()
        try await Task.sleep(for: .milliseconds(20)) // colouring waits for the next turn
        view.scroll(NSPoint(x: 0, y: 2000 + scrollOffset))
        window.setContentSize(NSSize(width: 400, height: 200 + growth))
        engine.view.layoutSubtreeIfNeeded()
        try await Task.sleep(for: .milliseconds(20))

        let layoutManager = try #require(view.layoutManager)
        let container = try #require(view.textContainer)
        for edge in [view.visibleRect.minY + 1, view.visibleRect.maxY - 1] {
            let point = NSPoint(x: 0, y: edge - view.textContainerOrigin.y)
            let offset = layoutManager.characterIndexForGlyph(at: layoutManager.glyphIndex(for: point, in: container))
            let line = (view.string as NSString).lineRange(for: NSRange(location: offset, length: 0))
            #expect(line.location > 0)
            #expect(color(at: line.location + 2, in: view) != nil, "the line at \(edge)")
        }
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

    /// The title-bar switch relies on hearing about it.
    @Test func growingPastTheLimitEndsHighlightingAndReportsIt() {
        let engine = TextViewEngine(theme: .standard())
        engine.text = "# Title\n"
        engine.language = .markdown
        var highlightingWhenReported: [Bool] = []
        engine.onModeChange = { [weak engine] in highlightingWhenReported.append(engine?.isHighlighting ?? true) }
        engine.text = String(repeating: "x", count: EditorLayout.highlightingLimit + 1)
        #expect(highlightingWhenReported.last == false)
    }
}
