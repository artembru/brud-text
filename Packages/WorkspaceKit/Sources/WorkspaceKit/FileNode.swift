import Foundation

/// One file or folder in the sidebar tree. Children load on first request,
/// so opening a huge folder never walks it all.
@MainActor
public final class FileNode {
    public let url: URL
    public let isDirectory: Bool
    /// nil until the folder's contents are first loaded.
    public private(set) var loadedChildren: [FileNode]?

    public init(url: URL, isDirectory: Bool) {
        self.url = url.standardizedFileURL
        self.isDirectory = isDirectory
    }

    public var name: String { url.lastPathComponent }

    /// The folder's visible contents: folders first, then files, in Finder's
    /// name order. Hidden files (dot-files, `.git`, `.DS_Store`) are left out.
    public func children() -> [FileNode] {
        if let loadedChildren { return loadedChildren }
        let loaded = Self.readChildren(of: url, reusing: [])
        loadedChildren = loaded
        return loaded
    }

    /// Re-reads a loaded folder, keeping the node of every entry that is still
    /// there so the outline keeps its expansion and selection.
    public func reload() {
        guard let previous = loadedChildren else { return }
        loadedChildren = Self.readChildren(of: url, reusing: previous)
    }

    /// The loaded node at `target`, searching only folders already loaded.
    public func node(at target: URL) -> FileNode? {
        let target = target.standardizedFileURL
        if url == target { return self }
        guard target.path.hasPrefix(url.path + "/") else { return nil }
        for child in loadedChildren ?? [] {
            if let found = child.node(at: target) { return found }
        }
        return nil
    }

    private static func readChildren(of folder: URL, reusing previous: [FileNode]) -> [FileNode] {
        let keys: [URLResourceKey] = [.isDirectoryKey]
        let entries = (try? FileManager.default.contentsOfDirectory(
            at: folder,
            includingPropertiesForKeys: keys,
            options: [.skipsHiddenFiles]
        )) ?? []
        let existing = Dictionary(previous.map { ($0.url, $0) }, uniquingKeysWith: { first, _ in first })
        let nodes = entries.map { entry in
            let isDirectory = (try? entry.resourceValues(forKeys: Set(keys)).isDirectory) ?? false
            if let kept = existing[entry.standardizedFileURL], kept.isDirectory == isDirectory { return kept }
            return FileNode(url: entry, isDirectory: isDirectory)
        }
        return nodes.sorted { first, second in
            if first.isDirectory != second.isDirectory { return first.isDirectory }
            return first.name.localizedStandardCompare(second.name) == .orderedAscending
        }
    }
}
