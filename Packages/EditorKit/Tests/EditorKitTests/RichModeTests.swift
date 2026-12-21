import AppKit
@testable import EditorKit
import MarkdownKit
import Testing
import ThemeKit

@MainActor
struct RichModeTests {
    /// The window keeps the engine's view laid out for the test's duration.
    private struct Harness {
        let engine: TextViewEngine
        let view: NSTextView
        let window: NSWindow
    }

    private func markdownEngine(_ text: String) throws -> Harness {
        let engine = TextViewEngine(theme: .standard())
        let window = NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: 700, height: 500),
            styleMask: [.titled],
            backing: .buffered,
            defer: false
        )
        window.contentView = engine.view
        engine.text = text
        engine.language = .markdown
        let scrollView = try #require(engine.view as? NSScrollView)
        return try Harness(engine: engine, view: #require(scrollView.documentView as? NSTextView), window: window)
    }

    private func fixture() throws -> String {
        let url = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
            .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
            .appending(path: "Fixtures/markdown/blocks.md")
        return try String(contentsOf: url, encoding: .utf8)
    }

    @Test func richModeIsOnlyForHighlightedMarkdown() {
        let engine = TextViewEngine(theme: .standard())
        engine.text = "# Title\n"
        engine.mode = .rich
        #expect(engine.mode == .source)
        engine.language = .markdown
        engine.mode = .rich
        #expect(engine.mode == .rich)
        engine.language = .plainText
        #expect(engine.mode == .source)
    }

    @Test func hiddenMarkersBecomeNullGlyphs() throws {
        let harness = try markdownEngine("text\n\n## Title\n")
        let engine = harness.engine, view = harness.view
        view.setSelectedRange(NSRange(location: 0, length: 0)) // caret away from the heading
        engine.mode = .rich
        engine.highlightVisibleTextForTesting(wholeDocument: true)
        let layoutManager = try #require(view.layoutManager)
        let markerGlyph = layoutManager.glyphIndexForCharacter(at: 6)
        let titleGlyph = layoutManager.glyphIndexForCharacter(at: 9)

        #expect(layoutManager.propertyForGlyph(at: markerGlyph) == .null)
        #expect(layoutManager.propertyForGlyph(at: titleGlyph) != .null)
    }

    /// Switching modes and moving through every line must never change a
    /// character, and source mode must come back fully plain.
    @Test func roundTripLeavesTheTextByteIdentical() throws {
        let original = try fixture()
        let harness = try markdownEngine(original)
        let engine = harness.engine, view = harness.view
        engine.mode = .rich
        let text = original as NSString
        var lineStart = 0
        while lineStart < text.length {
            view.setSelectedRange(NSRange(location: lineStart, length: 0))
            engine.highlightVisibleTextForTesting(wholeDocument: true)
            lineStart = NSMaxRange(text.lineRange(for: NSRange(location: lineStart, length: 0)))
        }
        engine.mode = .source

        #expect(engine.text == original)
        var hidden = false
        view.textStorage?.enumerateAttribute(
            .markdownHidden,
            in: NSRange(location: 0, length: text.length)
        ) { value, _, _ in hidden = hidden || value != nil }
        #expect(!hidden)
    }

    @Test func caretPositionSurvivesTheSwitch() throws {
        let harness = try markdownEngine("# A\n\nsome **bold** text\n")
        let engine = harness.engine, view = harness.view
        engine.selectedRange = NSRange(location: 12, length: 3)
        engine.mode = .rich
        engine.mode = .source
        #expect(engine.selectedRange == NSRange(location: 12, length: 3))
    }

    /// A report says null glyphs could hang past glyph 8192; hide markers far
    /// beyond it and lay everything out.
    @Test func hidingPastGlyph8192LaysOut() throws {
        let text = String(repeating: "## Heading with **bold** text\n\n", count: 1500)
        let harness = try markdownEngine(text)
        let engine = harness.engine, view = harness.view
        engine.mode = .rich
        engine.highlightVisibleTextForTesting(wholeDocument: true)
        let layoutManager = try #require(view.layoutManager)
        let container = try #require(view.textContainer)

        layoutManager.ensureLayout(for: container)

        let lastMarker = (text as NSString).range(of: "##", options: .backwards).location
        #expect(layoutManager.propertyForGlyph(at: layoutManager.glyphIndexForCharacter(at: lastMarker)) == .null)
        #expect(layoutManager.numberOfGlyphs > 8192)
    }
}
