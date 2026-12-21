import Foundation
import Testing
@testable import WorkspaceKit

@MainActor
struct WorkspaceTests {
    private let folder = FileManager.default.temporaryDirectory.appending(path: "brud-tree-\(UUID().uuidString)")

    private func make(_ paths: [String]) throws {
        for path in paths {
            let url = folder.appending(path: path)
            if path.hasSuffix("/") {
                try FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
            } else {
                try FileManager.default.createDirectory(
                    at: url.deletingLastPathComponent(),
                    withIntermediateDirectories: true
                )
                try Data().write(to: url)
            }
        }
    }

    @Test func foldersComeFirstInFinderOrderAndHiddenFilesAreLeftOut() throws {
        defer { try? FileManager.default.removeItem(at: folder) }
        try make(["b.md", "a10.md", "a2.md", "Notes/", ".git/", ".DS_Store", "archive/"])

        let names = FileNode(url: folder, isDirectory: true).children().map(\.name)

        #expect(names == ["archive", "Notes", "a2.md", "a10.md", "b.md"])
    }

    @Test func childrenLoadOnlyWhenAsked() throws {
        defer { try? FileManager.default.removeItem(at: folder) }
        try make(["Notes/today.md"])
        let root = FileNode(url: folder, isDirectory: true)
        let notes = try #require(root.children().first)

        #expect(notes.loadedChildren == nil)
        #expect(notes.children().map(\.name) == ["today.md"])
    }

    @Test func refreshKeepsExistingNodesAndAddsNewOnes() throws {
        defer { try? FileManager.default.removeItem(at: folder) }
        try make(["Notes/today.md"])
        let workspace = Workspace()
        workspace.open(folder: folder)
        let notes = try #require(workspace.root?.children().first)
        var changes: [WorkspaceChange] = []
        let owner = NSObject()
        workspace.addObserver(owner) { changes.append($0) }

        try make(["new.md"])
        workspace.refresh(folders: [folder])

        #expect(workspace.root?.children().first === notes)
        #expect(workspace.root?.children().map(\.name) == ["Notes", "new.md"])
        #expect(changes == [.contents(folder.standardizedFileURL)])
    }

    @Test func expansionAndSelectionNotifyOnlyWhenTheyChange() {
        let workspace = Workspace()
        let owner = NSObject()
        var changes: [WorkspaceChange] = []
        workspace.addObserver(owner) { changes.append($0) }
        let notes = folder.appending(path: "Notes")

        workspace.setExpanded(notes, true)
        workspace.setExpanded(notes, true)
        workspace.selectedFile = notes
        workspace.selectedFile = notes
        workspace.setExpanded(notes, false)

        #expect(changes == [
            .expansion(notes.standardizedFileURL, isExpanded: true),
            .selection,
            .expansion(notes.standardizedFileURL, isExpanded: false),
        ])
    }
}

@MainActor
struct FolderWatcherTests {
    @Test func reportsAFolderWhenAFileIsAddedInIt() async throws {
        let folder = FileManager.default.temporaryDirectory.appending(path: "brud-watch-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: folder) }
        var reported: [URL] = []
        let watcher = try #require(FolderWatcher(folder: folder) { reported += $0 })
        defer { watcher.stop() }
        try await Task.sleep(for: .milliseconds(300))

        try Data("x".utf8).write(to: folder.appending(path: "new.md"))
        for _ in 0 ..< 40 where reported.isEmpty {
            try await Task.sleep(for: .milliseconds(100))
        }

        #expect(reported.map { $0.resolvingSymlinksInPath().standardizedFileURL.path }
            .contains(folder.resolvingSymlinksInPath().standardizedFileURL.path))
    }
}
