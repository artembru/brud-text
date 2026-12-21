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
