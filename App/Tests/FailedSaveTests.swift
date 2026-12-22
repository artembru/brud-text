import AppKit
@testable import Brud_Text
import Testing
import WorkspaceKit

/// A save that fails must leave the document unsaved: closing still asks and
/// the session still keeps the text (AGENTS.md, "Destructive changes").
@MainActor
@Suite(.serialized)
struct FailedSaveTests {
    private let folder = FileManager.default.temporaryDirectory.appending(path: "brud-save-\(UUID().uuidString)")
    private var file: URL { folder.appending(path: "note.md") }

    /// "saved\n" on disk, "edited\n" in the editor.
    private func editedDocument() throws -> TextDocument {
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        try Data("saved\n".utf8).write(to: file)
        let document = try TextDocument(contentsOf: file, ofType: DocumentType.plainText)
        document.makeWindowControllers()
        document.editor?.text = "edited\n"
        document.updateChangeCount(.changeDone)
        return document
    }

    private func setWritable(_ writable: Bool) throws {
        try FileManager.default.setAttributes([.posixPermissions: writable ? 0o644 : 0o444], ofItemAtPath: file.path)
        try FileManager.default.setAttributes([.posixPermissions: writable ? 0o755 : 0o555], ofItemAtPath: folder.path)
    }

    private func cleanUp(_ document: TextDocument) {
        document.updateChangeCount(.changeCleared)
        document.close()
        try? setWritable(true)
        try? FileManager.default.removeItem(at: folder)
    }

    @Test func aFailedSaveLeavesTheDocumentEdited() async throws {
        let document = try editedDocument()
        defer { cleanUp(document) }
        try setWritable(false)

        await #expect(throws: (any Error).self) {
            try await document.save(to: file, ofType: DocumentType.plainText, for: .saveOperation)
        }

        #expect(try String(contentsOf: file, encoding: .utf8) == "saved\n")
        #expect(document.isDocumentEdited)
        #expect(document.sessionDocument.hasUnsavedText)

        try setWritable(true)
        try await document.save(to: file, ofType: DocumentType.plainText, for: .saveOperation)
        #expect(try String(contentsOf: file, encoding: .utf8) == "edited\n")
        #expect(!document.isDocumentEdited)
    }

    @Test func savingACopyLeavesTheDocumentEdited() async throws {
        let document = try editedDocument()
        defer { cleanUp(document) }
        let copy = folder.appending(path: "copy.md")

        try await document.save(to: copy, ofType: DocumentType.plainText, for: .saveToOperation)

        #expect(try String(contentsOf: copy, encoding: .utf8) == "edited\n")
        #expect(document.isDocumentEdited)
    }

    @Test func saveAsRecordsTheNewFileWithItsEncodingAndLineEnding() async throws {
        let document = try editedDocument()
        defer { cleanUp(document) }
        document.loaded.encoding = .isoLatin1
        document.loaded.lineEnding = .crlf
        document.editor?.text = "é\r\n"
        let renamed = folder.appending(path: "renamed.md")

        try await document.save(to: renamed, ofType: DocumentType.plainText, for: .saveAsOperation)

        #expect(try Data(contentsOf: renamed) == Data([0xE9, 0x0D, 0x0A]))
        #expect(!document.isDocumentEdited)
        document.loaded.encoding = .utf8 // not what the file holds any more
        document.updateChangeCount(.changeDone)
        #expect(document.isDocumentEdited)
    }
}
