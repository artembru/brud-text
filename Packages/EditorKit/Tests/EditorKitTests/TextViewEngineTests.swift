import AppKit
@testable import EditorKit
import Testing
import ThemeKit

@MainActor
struct TextViewEngineTests {
    @Test func textRoundTripsUnchanged() {
        let engine = TextViewEngine(theme: .standard())
        let original = "# Title\r\n\n- item \"quoted\" -- dash\n"
        engine.text = original
        #expect(engine.text == original)
    }

    @Test func selectionIsKept() {
        let engine = TextViewEngine(theme: .standard())
        engine.text = "hello world"
        engine.selectedRange = NSRange(location: 6, length: 5)
        #expect(engine.selectedRange == NSRange(location: 6, length: 5))
    }

    @Test func lineIndexFollowsLoadingAndEditing() {
        let engine = TextViewEngine(theme: .standard())
        engine.text = "one\ntwo\r\nthree"
        let textView = engine.textView as NSTextView?
        textView?.insertText("\n", replacementRange: NSRange(location: 0, length: 0))
        #expect(engine.lineIndex.lineCount == 4)
    }

    private func textView(of engine: TextViewEngine) throws -> EditorTextView {
        let scrollView = engine.scrollView
        return try #require(scrollView.documentView as? EditorTextView)
    }

    @Test func newLineKeepsTheIndentation() throws {
        let engine = TextViewEngine(theme: .standard())
        engine.text = "\t- item"
        let view = try textView(of: engine)
        view.setSelectedRange(NSRange(location: 7, length: 0))
        view.insertNewline(nil)
        #expect(engine.text == "\t- item\n\t")
    }

    @Test func newLineUsesTheFileLineEnding() throws {
        let engine = TextViewEngine(theme: .standard())
        engine.text = "a\r\nb"
        engine.lineEnding = "\r\n"
        let view = try textView(of: engine)
        view.setSelectedRange(NSRange(location: 4, length: 0))
        view.insertNewline(nil)
        #expect(engine.text == "a\r\nb\r\n")
    }

    @Test func shiftRightAndLeftChangeOnlyTheSelectedLines() throws {
        let engine = TextViewEngine(theme: .standard())
        engine.text = "one\ntwo\nthree"
        let view = try textView(of: engine)
        view.setSelectedRange(NSRange(location: 5, length: 0)) // in "two"
        view.shiftRight(nil)
        #expect(engine.text == "one\n\ttwo\nthree")
        view.shiftLeft(nil)
        #expect(engine.text == "one\ntwo\nthree")
    }

    @Test func softWrapCanBeTurnedOff() throws {
        let engine = TextViewEngine(theme: .standard())
        let view = try textView(of: engine)
        view.toggleSoftWrap(nil)
        #expect(view.textContainer?.widthTracksTextView == false)
        view.toggleSoftWrap(nil)
        #expect(view.textContainer?.widthTracksTextView == true)
    }

    @Test func lineNumbersCanBeHidden() throws {
        let engine = TextViewEngine(theme: .standard())
        let scrollView = engine.scrollView
        #expect(scrollView.rulersVisible)
        try textView(of: engine).toggleLineNumbers(nil)
        #expect(!scrollView.rulersVisible)
    }
}

@MainActor
struct EngineSettingsTests {
    @Test func settingsPropertiesReachTheView() throws {
        let engine = TextViewEngine(theme: .standard(editorFontSize: 16))
        let scrollView = engine.scrollView
        engine.showsLineNumbers = false
        #expect(!scrollView.rulersVisible)
        engine.wrapsLines = false
        let textView = try #require(scrollView.documentView as? NSTextView)
        #expect(textView.textContainer?.widthTracksTextView == false)
        engine.indentUnit = "  "
        engine.text = "a"
        textView.setSelectedRange(NSRange(location: 0, length: 0))
        (textView as? EditorTextView)?.shiftRight(nil)
        #expect(engine.text == "  a")
        #expect(textView.font?.pointSize == 16)
    }

    @Test func lineNumberChoiceSurvivesRichMode() {
        let engine = TextViewEngine(theme: .standard())
        engine.text = "# A\n"
        engine.language = .markdown
        engine.showsLineNumbers = false
        engine.mode = .rich
        engine.mode = .source
        #expect(!engine.showsLineNumbers)
    }

    /// Turning wrapping off and on again must not leave the text running
    /// under the minimap or past the window's edge.
    @Test func wrappedTextStaysInsideTheView() throws {
        let engine = TextViewEngine(theme: .standard())
        engine.view.frame = NSRect(x: 0, y: 0, width: 500, height: 300)
        engine.view.layoutSubtreeIfNeeded()
        let textContainer = try #require(engine.textView.textContainer)
        let room = textContainer.size.width
        #expect(room < 500)
        for wraps in [true, false, true] {
            engine.wrapsLines = wraps
            if wraps { #expect(textContainer.size.width == room) }
        }
    }
}
