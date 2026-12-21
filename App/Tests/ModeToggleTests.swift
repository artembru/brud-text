import AppKit
@testable import Brud_Text
import EditorKit
import Testing

@MainActor
struct ModeToggleTests {
    private func open(_ name: String) throws -> (TextDocument, ModeToggleView) {
        let url = FileManager.default.temporaryDirectory.appending(path: "\(UUID().uuidString)-\(name)")
        try Data("# Title\n\ntext\n".utf8).write(to: url)
        let document = try TextDocument(contentsOf: url, ofType: DocumentType.plainText)
        document.makeWindowControllers()
        let titlebar = try #require(document.windowControllers.first?.window?.standardWindowButton(.closeButton)?
            .superview)
        let toggle = try #require(titlebar.subviews.compactMap { $0 as? ModeToggleView }.first)
        return (document, toggle)
    }

    @Test func markdownShowsTheToggleAndItSwitchesModes() throws {
        let (document, toggle) = try open("note.md")
        #expect(!toggle.isHidden)
        toggle.onSelect?(.rich)
        #expect(document.editorModeForTesting == .rich)
        document.setEditorModeForTesting(.source) // as ⇧⌘M would
        #expect(document.editorModeForTesting == .source)
    }

    @Test func codeFilesHaveNoToggle() throws {
        let (_, toggle) = try open("tool.py")
        #expect(toggle.isHidden)
    }
}
