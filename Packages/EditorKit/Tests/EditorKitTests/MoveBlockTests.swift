import AppKit
@testable import EditorKit
import Testing
import ThemeKit

@MainActor
struct MoveBlockTests {
    @Test func moveBlockUpSwapsAndKeepsTheCaretInTheBlock() throws {
        let engine = TextViewEngine(theme: .standard())
        engine.text = "First.\n\nSecond line.\n"
        engine.language = .markdown
        let view = try #require((engine.view as? NSScrollView)?.documentView as? EditorTextView)
        view.setSelectedRange(NSRange(location: 11, length: 0)) // inside "Second"
        view.moveBlockUp(nil)
        #expect(engine.text == "Second line.\n\nFirst.\n")
        #expect(view.selectedRange().location == 3)
    }

    @Test func moveBlockIsOnlyForMarkdown() throws {
        let engine = TextViewEngine(theme: .standard())
        engine.language = .python
        let view = try #require((engine.view as? NSScrollView)?.documentView as? EditorTextView)
        #expect(view.onMoveBlock == nil)
    }
}

@MainActor
struct DragHandleTests {
    @Test func richModeHasAHandleAndAMarginForIt() throws {
        let engine = TextViewEngine(theme: .standard())
        engine.text = "One.\n\nTwo.\n\nThree.\n"
        engine.language = .markdown
        let view = try #require((engine.view as? NSScrollView)?.documentView as? EditorTextView)
        #expect(view.dragHandle == nil)
        engine.mode = .rich
        #expect(view.dragHandle != nil)
        #expect(view.textContainerInset.width == DragHandleLayout.gutter)
        engine.mode = .source
        #expect(view.dragHandle == nil)
    }

    @Test func richModeCentresAReadableColumnInWideViews() throws {
        let theme = Theme.standard()
        let engine = TextViewEngine(theme: theme)
        engine.text = "One.\n\nTwo.\n"
        engine.language = .markdown
        let scrollView = try #require(engine.view as? NSScrollView)
        let view = try #require(scrollView.documentView as? EditorTextView)
        engine.mode = .rich
        view.setFrameSize(NSSize(width: 1600, height: 400))
        let inset = view.textContainerInset.width
        #expect(inset > DragHandleLayout.gutter)
        #expect(abs(1600 - 2 * inset - theme.richMaxLineWidth) <= 1)
        view.setFrameSize(NSSize(width: 400, height: 400)) // narrow: back to the handle margin
        #expect(view.textContainerInset.width == DragHandleLayout.gutter)
        engine.mode = .source
        #expect(view.textContainerInset.width == EditorLayout.textInset.width)
    }

    @Test func dropMovesTheBlockSeveralPlacesInOneUndoStep() throws {
        let engine = TextViewEngine(theme: .standard())
        engine.text = "One.\n\nTwo.\n\nThree.\n"
        engine.language = .markdown
        let view = try #require((engine.view as? NSScrollView)?.documentView as? EditorTextView)
        let undo = UndoManager()
        undo.groupsByEvent = false
        let host = UndoHostForSlash(undo)
        view.delegate = host
        engine.moveBlock(at: 0, by: 2)
        #expect(engine.text == "Two.\n\nThree.\n\nOne.\n")
        undo.undo()
        #expect(engine.text == "One.\n\nTwo.\n\nThree.\n")
        withExtendedLifetime(host) {}
    }
}
