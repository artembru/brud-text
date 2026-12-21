import AppKit
@testable import EditorKit
import Testing
import ThemeKit

@MainActor
struct MultiCursorTests {
    private struct Harness {
        let engine: TextViewEngine
        let view: EditorTextView
        let window: NSWindow
        let undo: UndoManager
        let host: UndoHostForSlash
    }

    private func harness(_ text: String) throws -> Harness {
        let engine = TextViewEngine(theme: .standard())
        let window = NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: 600, height: 400),
            styleMask: [.titled],
            backing: .buffered,
            defer: false
        )
        window.contentView = engine.view
        engine.text = text
        let view = try #require((engine.view as? NSScrollView)?.documentView as? EditorTextView)
        let undo = UndoManager()
        undo.groupsByEvent = false
        let host = UndoHostForSlash(undo)
        view.delegate = host
        try view.layoutManager?.ensureLayout(for: #require(view.textContainer))
        return Harness(engine: engine, view: view, window: window, undo: undo, host: host)
    }

    private func type(_ text: String, in view: EditorTextView, undo: UndoManager) {
        undo.beginUndoGrouping()
        view.insertText(text, replacementRange: view.selectedRange())
        undo.endUndoGrouping()
    }

    @Test func cursorBelowTypesOnBothLinesAndUndoesInOneStep() throws {
        let test = try harness("one\ntwo\nthree")
        test.view.setSelectedRange(NSRange(location: 0, length: 0))
        test.view.addCursorBelow(nil)
        test.view.addCursorBelow(nil)
        #expect(test.view.multiCursor.isActive)
        type("- ", in: test.view, undo: test.undo)
        #expect(test.engine.text == "- one\n- two\n- three")
        test.undo.undo()
        #expect(test.engine.text == "one\ntwo\nthree")
    }

    @Test func nextOccurrenceThenTypingRenamesEach() throws {
        let test = try harness("cat and cat and cat")
        test.view.setSelectedRange(NSRange(location: 1, length: 0))
        test.view.addNextOccurrence(nil) // selects the word
        test.view.addNextOccurrence(nil)
        test.view.addNextOccurrence(nil)
        type("dog", in: test.view, undo: test.undo)
        #expect(test.engine.text == "dog and dog and dog")
    }

    @Test func selectAllOccurrencesAndSplitIntoLines() throws {
        let test = try harness("a = 1\nb = 1\nc = 1")
        test.view.setSelectedRange(NSRange(location: 4, length: 1))
        test.view.selectAllOccurrences(nil)
        type("2", in: test.view, undo: test.undo)
        #expect(test.engine.text == "a = 2\nb = 2\nc = 2")

        test.view.multiCursor.clear()
        test.view.setSelectedRange(NSRange(location: 0, length: (test.engine.text as NSString).length))
        test.view.splitSelectionIntoLines(nil)
        type(";", in: test.view, undo: test.undo)
        #expect(test.engine.text == "a = 2;\nb = 2;\nc = 2;")
    }

    @Test func backspaceAndEscape() throws {
        let test = try harness("ab\ncd")
        test.view.setSelectedRange(NSRange(location: 2, length: 0))
        test.view.multiCursor.add(NSRange(location: 5, length: 0))
        test.undo.beginUndoGrouping()
        test.view.doCommand(by: #selector(NSResponder.deleteBackward(_:)))
        test.undo.endUndoGrouping()
        #expect(test.engine.text == "a\nc")
        test.view.doCommand(by: #selector(NSResponder.cancelOperation(_:)))
        #expect(!test.view.multiCursor.isActive)
    }

    @Test func aPlainSelectionChangeReturnsToOneCursor() throws {
        let test = try harness("one\ntwo")
        test.view.setSelectedRange(NSRange(location: 0, length: 0))
        test.view.addCursorBelow(nil)
        test.view.setSelectedRange(NSRange(location: 2, length: 0)) // as a plain click would
        #expect(!test.view.multiCursor.isActive)
    }
}
