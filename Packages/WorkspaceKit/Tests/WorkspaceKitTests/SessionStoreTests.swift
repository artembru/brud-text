import Foundation
import Testing
@testable import WorkspaceKit

/// The session holds text the user has not saved anywhere else, so every
/// path that writes or reads it is tested.
struct SessionStoreTests {
    private let store = SessionStore(
        folder: FileManager.default.temporaryDirectory.appending(path: "brud-session-tests-\(UUID().uuidString)")
    )

    private func document(_ id: UUID, path: String?, unsaved: Bool) -> SessionDocument {
        SessionDocument(id: id, filePath: path, hasUnsavedText: unsaved, selectionLocation: 3, selectionLength: 1)
    }

    @Test func hostsNeverUseTheRealSession() {
        let real = SessionStore.standard(environment: [:])
        let underTest = SessionStore
            .standard(environment: ["XCTestConfigurationFilePath": "/tmp/x.xctestconfiguration"])
        #expect(real.folder.path.hasSuffix("Brud Text/Session"))
        #expect(underTest.folder.path != real.folder.path)
        #expect(underTest.folder.path.hasPrefix(FileManager.default.temporaryDirectory.path))
    }

    @Test func noSessionLoadsAsNil() throws {
        #expect(try store.load() == nil)
    }

    @Test func savedSessionAndUnsavedTextComeBack() throws {
        defer { try? FileManager.default.removeItem(at: store.folder) }
        let saved = UUID(), untitled = UUID()
        let session = Session(documents: [
            document(saved, path: "/tmp/notes.md", unsaved: false),
            document(untitled, path: nil, unsaved: true),
        ])

        try store.save(session, unsavedTexts: [untitled: "draft 🙂\r\nsecond line"])

        #expect(try store.load() == session)
        #expect(store.unsavedText(for: untitled) == "draft 🙂\r\nsecond line")
        #expect(store.unsavedText(for: saved) == nil)
    }

    @Test func buffersOfClosedOrSavedTabsAreRemoved() throws {
        defer { try? FileManager.default.removeItem(at: store.folder) }
        let first = UUID(), second = UUID()
        try store.save(
            Session(documents: [document(first, path: nil, unsaved: true), document(second, path: nil, unsaved: true)]),
            unsavedTexts: [first: "one", second: "two"]
        )

        try store.save(Session(documents: [document(first, path: nil, unsaved: true)]), unsavedTexts: [first: "one"])

        #expect(store.unsavedText(for: first) == "one")
        #expect(store.unsavedText(for: second) == nil)
    }

    @Test func formatOneSessionStillLoads() throws {
        defer { try? FileManager.default.removeItem(at: store.folder) }
        try FileManager.default.createDirectory(at: store.folder, withIntermediateDirectories: true)
        let id = UUID()
        let formatOne = """
        {"formatVersion": 1, "documents": [{"id": "\(id.uuidString)", "filePath": "/tmp/a.md",
        "hasUnsavedText": false, "selectionLocation": 2, "selectionLength": 0}]}
        """
        try Data(formatOne.utf8).write(to: store.folder.appending(path: "session.json"))

        let session = try #require(try store.load())

        #expect(session.formatVersion == Session.currentFormatVersion)
        #expect(session.folderPath == nil)
        #expect(session.documents.first?.id == id)
    }

    @Test func folderPathIsKept() throws {
        defer { try? FileManager.default.removeItem(at: store.folder) }
        try store.save(Session(documents: [], folderPath: "/tmp/notes"), unsavedTexts: [:])
        #expect(try store.load()?.folderPath == "/tmp/notes")
    }

    @Test func aSessionFromANewerAppIsRefusedNotMisread() throws {
        defer { try? FileManager.default.removeItem(at: store.folder) }
        try FileManager.default.createDirectory(at: store.folder, withIntermediateDirectories: true)
        try Data(#"{"formatVersion": 99, "documents": []}"#.utf8)
            .write(to: store.folder.appending(path: "session.json"))

        #expect(throws: SessionStoreError.unsupportedFormat(version: 99)) { try store.load() }
    }

    @Test func aDamagedSessionFileIsReportedNotCrashedOn() throws {
        defer { try? FileManager.default.removeItem(at: store.folder) }
        try FileManager.default.createDirectory(at: store.folder, withIntermediateDirectories: true)
        try Data("not json".utf8).write(to: store.folder.appending(path: "session.json"))

        #expect(throws: SessionStoreError.self) { try store.load() }
    }

    @Test func anExistingFileThatCannotBeReadIsReportedNotTakenForNoSession() throws {
        defer { try? FileManager.default.removeItem(at: store.folder) }
        try store.save(Session(documents: []), unsavedTexts: [:])
        let file = store.folder.appending(path: "session.json")
        try FileManager.default.setAttributes([.posixPermissions: 0o000], ofItemAtPath: file.path)

        #expect(throws: SessionStoreError.self) { try store.load() }
    }
}
