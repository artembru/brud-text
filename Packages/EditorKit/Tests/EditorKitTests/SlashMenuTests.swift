import AppKit
@testable import EditorKit
import Testing
import ThemeKit

@MainActor
struct SlashMenuTests {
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
        engine.language = .markdown
        let scrollView = engine.scrollView
        let view = try #require(scrollView.documentView as? EditorTextView)
        let undo = UndoManager()
        let host = UndoHostForSlash(undo)
        view.delegate = host
        view.setSelectedRange(NSRange(location: (text as NSString).length, length: 0))
        return Harness(engine: engine, view: view, window: window, undo: undo, host: host)
    }

    /// AppKit wraps each key press in an undo group; tests have no events,
    /// so they do it themselves.
    private func asOneEvent(_ undo: UndoManager, _ work: () -> Void) {
        undo.beginUndoGrouping()
        work()
        undo.endUndoGrouping()
    }

    @Test func slashAtLineStartOpensAndAfterAWordDoesNot() throws {
        let start = try harness("note\n")
        start.view.insertText("/", replacementRange: start.view.selectedRange())
        #expect(start.view.slashMenu?.isOpen == true)

        let word = try harness("and")
        word.view.insertText("/", replacementRange: word.view.selectedRange())
        #expect(word.view.slashMenu?.isOpen == false)
    }

    @Test func typingFiltersAndReturnInsertsTheBlock() throws {
        let test = try harness("")
        for character in ["/", "t", "a", "b"] {
            test.view.insertText(character, replacementRange: test.view.selectedRange())
        }
        test.view.doCommand(by: #selector(NSResponder.insertNewline(_:)))

        #expect(test.engine.text == "|  |  |\n| --- | --- |\n|  |  |")
        #expect(test.view.selectedRange() == NSRange(location: 2, length: 0))
        #expect(test.view.slashMenu?.isOpen == false)
    }

    @Test func aMismatchHidesTheListAndBackspaceBringsItBack() throws {
        let test = try harness("")
        for character in ["/", "h", "e", "a", "x"] {
            test.view.insertText(character, replacementRange: test.view.selectedRange())
        }
        #expect(test.view.slashMenu?.isOpen == true) // still following the "/"
        test.view.deleteBackward(nil)
        test.view.doCommand(by: #selector(NSResponder.insertNewline(_:)))
        #expect(test.engine.text.hasPrefix("#"), "Return picks a heading again: \(test.engine.text)")
    }

    @Test func oneUndoRestoresTheTypedQuery() throws {
        let test = try harness("")
        test.undo.groupsByEvent = false
        for character in ["/", "q", "u"] {
            asOneEvent(test.undo) { test.view.insertText(character, replacementRange: test.view.selectedRange()) }
        }
        asOneEvent(test.undo) { test.view.slashMenu?.accept() }
        #expect(test.engine.text == "> ")
        test.undo.undo()
        #expect(test.engine.text == "/qu")
    }

    @Test func escapeClosesAndLeavesTheText() throws {
        let test = try harness("")
        test.view.insertText("/", replacementRange: test.view.selectedRange())
        test.view.doCommand(by: #selector(NSResponder.cancelOperation(_:)))
        #expect(test.view.slashMenu?.isOpen == false)
        #expect(test.engine.text == "/")
    }

    @Test func plainTextHasNoSlashMenu() {
        let engine = TextViewEngine(theme: .standard())
        engine.language = .python
        let view = engine.textView
        #expect(view.slashMenu == nil)
    }
}

/// Supplies an undo manager to a text view outside a document window.
final class UndoHostForSlash: NSObject, NSTextViewDelegate {
    let manager: UndoManager
    init(_ manager: UndoManager) { self.manager = manager }
    func undoManager(for _: NSTextView) -> UndoManager? { manager }
}
