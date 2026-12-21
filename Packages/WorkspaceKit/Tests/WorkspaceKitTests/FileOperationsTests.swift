import Foundation
import Testing
@testable import WorkspaceKit

/// File actions change the person's files, so each is tested on real files.
struct FileOperationsTests {
    private func folder() throws -> URL {
        let url = FileManager.default.temporaryDirectory.appending(path: "brud-files-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
        return url
    }

    @Test func newFilesAndFoldersGetFreeNames() throws {
        let folder = try folder()
        defer { try? FileManager.default.removeItem(at: folder) }
        #expect(try FileOperations.createFile(in: folder).lastPathComponent == "Untitled.md")
        #expect(try FileOperations.createFile(in: folder).lastPathComponent == "Untitled 2.md")
        #expect(try FileOperations.createFolder(in: folder).lastPathComponent == "New Folder")
        #expect(try FileOperations.createFolder(in: folder).lastPathComponent == "New Folder 2")
    }

    @Test func renameKeepsTheContentsAndRefusesClashes() throws {
        let folder = try folder()
        defer { try? FileManager.default.removeItem(at: folder) }
        let note = folder.appending(path: "a.md")
        try Data("text".utf8).write(to: note)
        try Data("other".utf8).write(to: folder.appending(path: "b.md"))
        let renamed = try FileOperations.rename(note, to: " c.md ")
        #expect(renamed.lastPathComponent == "c.md")
        #expect(try String(contentsOf: renamed, encoding: .utf8) == "text")
        #expect(throws: FileOperationError.alreadyExists("b.md")) { try FileOperations.rename(renamed, to: "b.md") }
        #expect(throws: FileOperationError.invalidName("x/y")) { try FileOperations.rename(renamed, to: "x/y") }
        #expect(try FileOperations.rename(renamed, to: "C.md").lastPathComponent == "C.md")
    }

    @Test func removingMovesToTheTrash() throws {
        let folder = try folder()
        defer { try? FileManager.default.removeItem(at: folder) }
        let note = folder.appending(path: "trash me.md")
        try Data("bye".utf8).write(to: note)
        let trashed = try FileOperations.moveToTrash(note)
        #expect(!FileManager.default.fileExists(atPath: note.path))
        if let trashed {
            #expect(FileManager.default.fileExists(atPath: trashed.path))
            try? FileManager.default.removeItem(at: trashed) // tidy the Trash after the test
        }
    }
}
