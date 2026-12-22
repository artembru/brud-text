import AppKit
@testable import Brud_Text
import Testing
import WorkspaceKit

/// Restoring the session can lose text, so the duplicate-file case is tested
/// against real files (AGENTS.md, "Destructive changes").
@MainActor
@Suite(.serialized)
struct SessionRestoreTests {
    private func folder() throws -> URL {
        let url = FileManager.default.temporaryDirectory.appending(path: "brud-restore-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
        return url
    }

    private func documents(for url: URL) -> [TextDocument] {
        NSDocumentController.shared.documents.compactMap { $0 as? TextDocument }.filter {
            $0.fileURL?.standardizedFileURL == url.standardizedFileURL
        }
    }

    @Test func aFileOpenedAtLaunchIsNotRestoredASecondTime() throws {
        let folder = try folder()
        defer { try? FileManager.default.removeItem(at: folder) }
        let file = folder.appending(path: "note.md")
        try Data("on disk\n".utf8).write(to: file)
        let store = SessionStore(folder: folder.appending(path: "Session"))
        let tabID = UUID()
        try store.save(
            Session(documents: [SessionDocument(
                id: tabID,
                filePath: file.path,
                hasUnsavedText: true,
                selectionLocation: 0,
                selectionLength: 0
            )]),
            unsavedTexts: [tabID: "edited, not saved\n"]
        )

        // The launch opened the file first, as Finder does.
        let opened = try TextDocument(contentsOf: file, ofType: DocumentType.plainText)
        NSDocumentController.shared.addDocument(opened)
        opened.makeWindowControllers()
        defer {
            for document in documents(for: file) {
                document.updateChangeCount(.changeCleared)
                document.close()
            }
        }

        #expect(SessionController(store: store).restore())

        #expect(documents(for: file).count == 1)
        #expect(opened.sessionID == tabID)
        #expect(opened.currentText == "edited, not saved\n")
        #expect(opened.isDocumentEdited)
        #expect(try String(contentsOf: file, encoding: .utf8) == "on disk\n")
    }

    /// An edited note that only the session could keep.
    private func editedNote(_ text: String) -> TextDocument {
        let document = TextDocument()
        NSDocumentController.shared.addDocument(document)
        document.makeWindowControllers()
        document.editor?.text = text
        document.updateChangeCount(.changeDone)
        return document
    }

    private func discard(_ document: TextDocument) {
        document.updateChangeCount(.changeCleared)
        document.close()
    }

    @Test func quittingKeepsDocumentsEditedWhenTheSessionCannotBeSaved() throws {
        let folder = try folder()
        defer { try? FileManager.default.removeItem(at: folder) }
        let blocker = folder.appending(path: "blocker")
        try Data().write(to: blocker) // a file where the session's parent folder should be
        let store = SessionStore(folder: blocker.appending(path: "Session"))
        let controller = SessionController(store: store)
        let note = editedNote("only copy\n")
        defer { discard(note) }

        _ = controller.prepareToTerminate()
        #expect(note.isDocumentEdited)

        // The person cancelled quitting, the disk works again, and they retry.
        try FileManager.default.removeItem(at: blocker)
        _ = controller.prepareToTerminate()
        #expect(!note.isDocumentEdited)
        #expect(store.unsavedText(for: note.sessionID) == "only copy\n")
    }
}
