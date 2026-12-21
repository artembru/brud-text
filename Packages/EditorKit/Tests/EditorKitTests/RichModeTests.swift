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
        let scrollView = engine.scrollView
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

    @Test func hiddenMarkersTakeNoSpaceAndKeepTheLineWhole() throws {
        let harness = try markdownEngine("text\n\n## Title\n")
        let engine = harness.engine, view = harness.view
        view.setSelectedRange(NSRange(location: 0, length: 0)) // caret away from the heading
        engine.mode = .rich
        engine.highlightVisibleTextForTesting(wholeDocument: true)
        let layoutManager = try #require(view.layoutManager)
        let markerGlyph = layoutManager.glyphIndexForCharacter(at: 6)
        let titleGlyph = layoutManager.glyphIndexForCharacter(at: 9)

        #expect(layoutManager.propertyForGlyph(at: markerGlyph) == .controlCharacter)
        #expect(layoutManager.propertyForGlyph(at: titleGlyph) == [])
        // The title starts the line at the margin, on the marker's own line.
        let markerLine = layoutManager.lineFragmentRect(forGlyphAt: markerGlyph, effectiveRange: nil)
        let titleLine = layoutManager.lineFragmentRect(forGlyphAt: titleGlyph, effectiveRange: nil)
        #expect(markerLine == titleLine)
        #expect(layoutManager.location(forGlyphAt: titleGlyph).x <= EditorLayout.textInset.width + 1)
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
        #expect(
            layoutManager
                .propertyForGlyph(at: layoutManager.glyphIndexForCharacter(at: lastMarker)) == .controlCharacter
        )
        #expect(layoutManager.numberOfGlyphs > 8192)
    }

    @Test func bulletsAreDrawnAsBulletGlyphs() throws {
        let harness = try markdownEngine("text\n\n- item\n")
        let engine = harness.engine, view = harness.view
        view.setSelectedRange(NSRange(location: 0, length: 0))
        engine.mode = .rich
        engine.highlightVisibleTextForTesting(wholeDocument: true)
        let layoutManager = try #require(view.layoutManager)
        let glyph = layoutManager.cgGlyph(at: layoutManager.glyphIndexForCharacter(at: 6))
        let font = try #require(view.textStorage?.attribute(.font, at: 6, effectiveRange: nil) as? NSFont)
        var bullet: UniChar = 0x2022
        var expected: CGGlyph = 0
        _ = CTFontGetGlyphsForCharacters(font, &bullet, &expected, 1)

        #expect(glyph == expected)
        #expect(engine.text == "text\n\n- item\n")
    }

    @Test func togglingATaskEditsTheTextAndCanBeUndone() throws {
        let harness = try markdownEngine("- [ ] buy milk\n")
        let view = try #require(harness.view as? EditorTextView)
        let undo = UndoManager()
        let host = UndoHost(undo)
        view.delegate = host
        view.allowsUndo = true

        view.toggleTask(range: NSRange(location: 2, length: 3), isChecked: false)
        #expect(harness.engine.text == "- [x] buy milk\n")
        undo.undo()
        #expect(harness.engine.text == "- [ ] buy milk\n")
        withExtendedLifetime(host) {}
    }
}

/// Supplies an undo manager to a text view outside a document window.
private final class UndoHost: NSObject, NSTextViewDelegate {
    let manager: UndoManager
    init(_ manager: UndoManager) { self.manager = manager }
    func undoManager(for _: NSTextView) -> UndoManager? { manager }
}

@MainActor
struct ReadOnlyViewTests {
    @Test func aLookOnlyViewHidesMarkersOnEveryLineAndHasNoHandle() throws {
        let engine = TextViewEngine(theme: .standard())
        engine.text = "# Title\n\nText.\n"
        engine.language = .markdown
        engine.isEditable = false
        engine.mode = .rich
        engine.highlightVisibleTextForTesting(wholeDocument: true)
        let storage = try #require(engine.textView.textStorage)
        #expect(storage.attribute(.markdownHidden, at: 0, effectiveRange: nil) != nil) // "#" on line 1
        #expect(engine.textView.dragHandle == nil)
        #expect(!engine.textView.isSelectable)
    }
}

@MainActor
struct IncrementalRichStylingTests {
    @Test func onlyUnstyledTextIsStyledAndTheCaretLineFollows() throws {
        let text = (0 ..< 200).map { "Line **\($0)** of text." }.joined(separator: "\n\n") + "\n"
        let engine = TextViewEngine(theme: .standard())
        engine.text = text
        engine.language = .markdown
        engine.mode = .rich
        let tree = try #require(engine.highlighter?.markdownTree)
        let rich = engine.richMode
        let theme = Theme.standard()
        rich.invalidate() // switching modes already styled what an off-screen view "shows"
        let start = rich.styledCharacters

        rich.style(NSRange(location: 0, length: 1000), tree: tree, theme: theme)
        #expect(rich.styledCharacters - start == 1000)
        rich.style(NSRange(location: 0, length: 1000), tree: tree, theme: theme)
        #expect(rich.styledCharacters - start == 1000) // nothing new
        rich.style(NSRange(location: 500, length: 1000), tree: tree, theme: theme)
        #expect(rich.styledCharacters - start == 1500) // only the 500 that scrolled in

        // Moving the caret restyles the old and new caret lines only.
        let target = (text as NSString).range(of: "Line **3**")
        engine.textView.setSelectedRange(NSRange(location: target.location, length: 0))
        let before = rich.styledCharacters
        rich.style(NSRange(location: 0, length: 1500), tree: tree, theme: theme)
        let caretLine = (text as NSString).lineRange(for: target)
        let firstLine = (text as NSString).lineRange(for: NSRange(location: 0, length: 0))
        #expect(rich.styledCharacters - before == caretLine.length + firstLine.length)
        let stars = (text as NSString).range(of: "**3**").location
        #expect(engine.textView.textStorage?.attribute(.markdownHidden, at: stars, effectiveRange: nil) == nil)
        let otherStars = (text as NSString).range(of: "**4**").location
        #expect(engine.textView.textStorage?.attribute(.markdownHidden, at: otherStars, effectiveRange: nil) != nil)
    }
}
