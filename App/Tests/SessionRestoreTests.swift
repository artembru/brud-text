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
        #expect(try store.unsavedText(for: note.sessionID) == "only copy\n")
    }

    /// Every file below `folder`, by content.
    private func contents(of folder: URL) -> [String] {
        let files = FileManager.default.enumerator(at: folder, includingPropertiesForKeys: nil)?
            .compactMap { $0 as? URL } ?? []
        return files.compactMap { try? String(contentsOf: $0, encoding: .utf8) }
    }

    @Test(arguments: ["not json", #"{"formatVersion": 99, "documents": []}"#])
    func anUnreadableSessionIsKeptWhenANewOneIsSaved(sessionFile: String) throws {
        let folder = try folder()
        defer { try? FileManager.default.removeItem(at: folder) }
        let store = SessionStore(folder: folder.appending(path: "Session"))
        let buffers = store.folder.appending(path: "buffers")
        try FileManager.default.createDirectory(at: buffers, withIntermediateDirectories: true)
        try Data(sessionFile.utf8).write(to: store.folder.appending(path: "session.json"))
        try Data("old draft".utf8).write(to: buffers.appending(path: "\(UUID().uuidString).txt"))
        var backup: URL?
        let controller = SessionController(store: store) { problem in
            if case let .movedAside(url) = problem { backup = url }
        }

        #expect(!controller.restore())
        #expect(try contents(of: #require(backup)).contains("old draft")) // the person is told where it is
        let note = editedNote("new draft")
        defer { discard(note) }
        controller.saveNow()

        #expect(contents(of: folder).contains(sessionFile))
        #expect(contents(of: folder).contains("old draft"))
        #expect(try store.unsavedText(for: note.sessionID) == "new draft")
    }

    @Test func anUnreadableSessionThatCannotBeMovedIsNotOverwritten() throws {
        let folder = try folder()
        defer { try? FileManager.default.removeItem(at: folder) }
        let store = SessionStore(folder: folder.appending(path: "Session"))
        let buffers = store.folder.appending(path: "buffers")
        try FileManager.default.createDirectory(at: buffers, withIntermediateDirectories: true)
        try Data("not json".utf8).write(to: store.folder.appending(path: "session.json"))
        try Data("old draft".utf8).write(to: buffers.appending(path: "\(UUID().uuidString).txt"))
        func setMovable(_ movable: Bool) throws {
            try FileManager.default.setAttributes(
                [.posixPermissions: movable ? 0o755 : 0o555], ofItemAtPath: folder.path
            )
        }
        try setMovable(false)
        defer { try? setMovable(true) }
        var leftInPlace = false
        let controller = SessionController(store: store) { problem in
            if case .leftInPlace = problem { leftInPlace = true }
        }

        #expect(!controller.restore())
        #expect(leftInPlace)
        let note = editedNote("new draft")
        defer { discard(note) }
        #expect(!controller.prepareToTerminate())
        #expect(note.isDocumentEdited)
        #expect(contents(of: store.folder).sorted() == ["not json", "old draft"])

        try setMovable(true)
        #expect(controller.saveNow())
        #expect(contents(of: folder).contains("old draft"))
        #expect(try store.unsavedText(for: note.sessionID) == "new draft")
    }

    private enum Damage: CaseIterable {
        case notUTF8, noPermission

        static let bytes = Data([0x64, 0x72, 0x61, 0x66, 0x74, 0xFF, 0xFE])

        func apply(to file: URL) throws {
            switch self {
            case .notUTF8: try Self.bytes.write(to: file)
            case .noPermission:
                try FileManager.default.setAttributes([.posixPermissions: 0o000], ofItemAtPath: file.path)
            }
        }
    }

    /// The raw bytes of every file below `folder`, made readable first.
    private func rawContents(of folder: URL) -> [Data] {
        let files = FileManager.default.enumerator(at: folder, includingPropertiesForKeys: nil)?
            .compactMap { $0 as? URL } ?? []
        return files.compactMap { file in
            guard (try? file.resourceValues(forKeys: [.isRegularFileKey]))?.isRegularFile == true else { return nil }
            try? FileManager.default.setAttributes([.posixPermissions: 0o644], ofItemAtPath: file.path)
            return try? Data(contentsOf: file)
        }
    }

    @Test(arguments: Damage.allCases, [true, false])
    private func aDraftThatCannotBeReadIsNeverDeleted(damage: Damage, hasFile: Bool) throws {
        let folder = try folder()
        defer { try? FileManager.default.removeItem(at: folder) }
        let file = folder.appending(path: "note.md")
        try Data("on disk\n".utf8).write(to: file)
        let store = SessionStore(folder: folder.appending(path: "Session"))
        let tabID = UUID()
        try store.save(
            Session(documents: [SessionDocument(
                id: tabID,
                filePath: hasFile ? file.path : nil,
                hasUnsavedText: true,
                selectionLocation: 0,
                selectionLength: 0
            )]),
            unsavedTexts: [tabID: "the only copy"]
        )
        let draft = store.folder.appending(path: "buffers/\(tabID.uuidString).txt")
        try damage.apply(to: draft)
        let expected = damage == .notUTF8 ? Damage.bytes : Data("the only copy".utf8)
        defer { documents(for: file).forEach(discard) }

        var reported: URL?
        let controller = SessionController(store: store) { problem in
            if case let .draftsKept(1, url) = problem { reported = url }
        }
        #expect(controller.restore() == hasFile)
        #expect(reported == store.unreadableDraftsFolder)
        // The tab goes on being used: its new draft must not replace the old one.
        for document in documents(for: file) {
            document.editor?.text = "typed since"
            document.updateChangeCount(.changeDone)
        }
        controller.saveNow()

        #expect(rawContents(of: store.unreadableDraftsFolder) == [expected])
    }

    @Test func anUnreadableDraftThatCannotBeMovedStaysInTheSession() throws {
        let folder = try folder()
        defer { try? FileManager.default.removeItem(at: folder) }
        let file = folder.appending(path: "note.md")
        try Data("on disk\n".utf8).write(to: file)
        let store = SessionStore(folder: folder.appending(path: "Session"))
        let tabID = UUID()
        let tab = SessionDocument(
            id: tabID, filePath: file.path, hasUnsavedText: true, selectionLocation: 0, selectionLength: 0
        )
        try store.save(Session(documents: [tab]), unsavedTexts: [tabID: "draft"])
        let draft = store.buffersFolder.appending(path: "\(tabID.uuidString).txt")
        try Damage.notUTF8.apply(to: draft)
        try Data().write(to: store.unreadableDraftsFolder) // a file where the folder should go
        defer { documents(for: file).forEach(discard) }

        var reported: URL?
        let controller = SessionController(store: store) { problem in
            if case let .draftsKept(1, url) = problem { reported = url }
        }
        #expect(controller.restore())
        #expect(reported == store.buffersFolder)
        for document in documents(for: file) {
            document.editor?.text = "typed since"
            document.updateChangeCount(.changeDone)
        }
        #expect(controller.saveNow())
        #expect(controller.saveNow())

        #expect(try Data(contentsOf: draft) == Damage.bytes)
    }
}
