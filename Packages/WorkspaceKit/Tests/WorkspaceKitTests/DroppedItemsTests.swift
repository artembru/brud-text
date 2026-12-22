import Foundation
import Testing
@testable import WorkspaceKit

struct DroppedItemsTests {
    @Test func filesKeepTheirOrderAndTheFirstFolderWins() throws {
        let root = FileManager.default.temporaryDirectory.appending(path: "brud-items-\(UUID().uuidString)")
            .resolvingSymlinksInPath()
        defer { try? FileManager.default.removeItem(at: root) }
        for name in ["first", "second", "Tool.app"] {
            try FileManager.default.createDirectory(
                at: root.appending(path: name), withIntermediateDirectories: true
            )
        }
        let note = root.appending(path: "b.md")
        let other = root.appending(path: "a.txt")
        for file in [note, other] { try Data("x".utf8).write(to: file) }
        let alias = root.appending(path: "alias")
        try URL.writeBookmarkData(
            note.bookmarkData(options: .suitableForBookmarkFile), to: alias
        )
        let app = root.appending(path: "Tool.app")

        let items = DroppedItems(urls: [
            note, root.appending(path: "first"), other, alias, app, root.appending(path: "second"), other,
        ])

        // A package counts as a file, so opening it gives the usual error.
        #expect(items.files.map(\.lastPathComponent) == ["b.md", "a.txt", "Tool.app"])
        #expect(items.folder?.lastPathComponent == "first")
    }
}
