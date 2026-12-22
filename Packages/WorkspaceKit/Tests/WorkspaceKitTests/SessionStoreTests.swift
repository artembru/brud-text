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

    @Test func eachAppKeepsItsOwnSession() {
        let released = SessionStore.standard(appName: "Brud Text", environment: [:])
        let development = SessionStore.standard(appName: "Brud Text Dev", environment: [:])
        #expect(released.folder.path.hasSuffix("Application Support/Brud Text/Session"))
        #expect(development.folder.path.hasSuffix("Application Support/Brud Text Dev/Session"))
    }

    @Test func aTestRunGetsATemporarySession() {
        let underTest = SessionStore
            .standard(appName: "Brud Text", environment: ["XCTestConfigurationFilePath": "/tmp/x.xctestconfiguration"])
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
        #expect(try store.unsavedText(for: untitled) == "draft 🙂\r\nsecond line")
        #expect(try store.unsavedText(for: saved) == nil)
    }

    @Test func buffersOfClosedOrSavedTabsAreRemoved() throws {
        defer { try? FileManager.default.removeItem(at: store.folder) }
        let first = UUID(), second = UUID()
        try store.save(
            Session(documents: [document(first, path: nil, unsaved: true), document(second, path: nil, unsaved: true)]),
            unsavedTexts: [first: "one", second: "two"]
        )

        try store.save(Session(documents: [document(first, path: nil, unsaved: true)]), unsavedTexts: [first: "one"])

        #expect(try store.unsavedText(for: first) == "one")
        #expect(try store.unsavedText(for: second) == nil)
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

    @Test func aDraftThatCannotBeReadIsReportedAndOutlivesItsTab() throws {
        defer { try? FileManager.default.removeItem(at: store.folder) }
        let id = UUID()
        try store.save(Session(documents: [document(id, path: nil, unsaved: true)]), unsavedTexts: [id: "draft"])
        let draft = store.folder.appending(path: "buffers/\(id.uuidString).txt")
        try Data([0xFF, 0xFE]).write(to: draft)

        #expect(throws: SessionStoreError.self) { try store.unsavedText(for: id) }
        try store.save(Session(documents: []), unsavedTexts: [:])
        #expect(try Data(contentsOf: draft) == Data([0xFF, 0xFE]))
    }
}
