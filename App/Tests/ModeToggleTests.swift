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

    /// A click must reach the control, not the window frame, and flip it.
    @Test func aClickTurnsLivePreviewOnAndOff() throws {
        let (document, toggle) = try open("click.md")
        let window = try #require(document.windowControllers.first?.window)
        window.setFrame(NSRect(x: 100, y: 100, width: 800, height: 600), display: true)
        toggle.superview?.layoutSubtreeIfNeeded()
        #expect(toggle.frame.width > 60 && toggle.frame.height >= ModeToggleLayout.target)
        let root = try #require(window.contentView?.superview)
        let center = toggle.convert(NSPoint(x: toggle.bounds.maxX - 8, y: toggle.bounds.midY), to: nil)
        let hit = root.hitTest(root.convert(center, from: nil))
        #expect(hit === toggle || hit?.isDescendant(of: toggle) == true)
        #expect(!toggle.isOn)
        #expect(toggle.accessibilityPerformPress())
        #expect(document.editorModeForTesting == .rich)
        #expect(toggle.isOn)
    }
}
