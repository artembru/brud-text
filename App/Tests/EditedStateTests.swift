import AppKit
@testable import Brud_Text
import Testing
@testable import WorkspaceKit

/// AppKit reports a run of typing, or of deleting, as one change. The unsaved
/// dot and the session must follow every keystroke, not only the first.
@MainActor
@Suite(.serialized)
struct EditedStateTests {
    private let saved = "saved\n"

    private struct OpenFile {
        let document: TextDocument
        let view: NSTextView
        let url: URL
    }

    private func open() throws -> OpenFile {
        let url = FileManager.default.temporaryDirectory.appending(path: "brud-dot-\(UUID().uuidString).md")
        try Data(saved.utf8).write(to: url)
        let document = try TextDocument(contentsOf: url, ofType: DocumentType.plainText)
        NSDocumentController.shared.addDocument(document)
        document.makeWindowControllers()
        let root = try #require(document.windowControllers.first?.window?.contentView)
        return try OpenFile(document: document, view: #require(textView(in: root)), url: url)
    }

    private func textView(in view: NSView) -> NSTextView? {
        (view as? NSTextView) ?? view.subviews.lazy.compactMap { textView(in: $0) }.first
    }

    private func close(_ document: TextDocument, _ url: URL) {
        document.updateChangeCount(.changeCleared)
        document.close()
        try? FileManager.default.removeItem(at: url)
    }

    /// One keystroke, and the end of its event, where AppKit closes the undo group.
    private func press(_ document: TextDocument, _ key: () -> Void) {
        key()
        while let undoManager = document.undoManager, undoManager.groupingLevel > 0 {
            undoManager.endUndoGrouping()
        }
    }

    private func type(_ text: String, _ document: TextDocument, _ view: NSTextView) {
        for character in text {
            press(document) { view.insertText(String(character), replacementRange: view.selectedRange()) }
        }
    }

    private func delete(_ count: Int, _ document: TextDocument, _ view: NSTextView) {
        for _ in 0 ..< count { press(document) { view.deleteBackward(nil) } }
    }

    private func showsDot(_ document: TextDocument) -> Bool? {
        document.windowControllers.first?.window?.isDocumentEdited
    }

    @Test func typingAndDeletingItAgainClearsTheDot() throws {
        let file = try open()
        let (document, view) = (file.document, file.view)
        defer { close(document, file.url) }
        view.setSelectedRange(NSRange(location: 0, length: 0))
        type("abc", document, view)
        #expect(showsDot(document) == true)
        delete(3, document, view)
        #expect(view.string == saved)
        #expect(!document.isDocumentEdited)
        #expect(showsDot(document) == false)
    }

    @Test func deletingPastTheSavedTextShowsTheDotAgain() throws {
        let file = try open()
        let (document, view) = (file.document, file.view)
        defer { close(document, file.url) }
        view.setSelectedRange(NSRange(location: 3, length: 0))
        type("x", document, view)
        delete(1, document, view)
        #expect(showsDot(document) == false)
        delete(1, document, view)
        #expect(document.isDocumentEdited)
        #expect(showsDot(document) == true)
    }

    @Test func theSessionKeepsWhatWasTypedAfterItsLastSave() async throws {
        let file = try open()
        let (document, view) = (file.document, file.view)
        defer { close(document, file.url) }
        view.setSelectedRange(NSRange(location: 0, length: 0))
        type("a", document, view)
        try await Task.sleep(for: .seconds(1.3))
        type("bcd", document, view)
        try await Task.sleep(for: .seconds(1.3))
        let store = SessionStore.standard(appName: AppIdentity.name)
        #expect(try store.unsavedText(for: document.sessionID) == "abcd" + saved)
    }
}
