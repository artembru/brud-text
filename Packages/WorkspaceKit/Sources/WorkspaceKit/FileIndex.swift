import Foundation

/// Every file under a folder, as paths relative to it, for quick open.
/// Built off the main thread with the sidebar's rules: hidden files and
/// folders are skipped, links are not followed, and the count is capped so a
/// home folder cannot stall it.
public struct FileIndex: Sendable, Equatable {
    public static let fileLimit = 50000

    public let root: URL
    public let relativePaths: [String]
    /// True when the folder held more files than `fileLimit`.
    public let isTruncated: Bool

    public static func build(root: URL, limit: Int = fileLimit) async -> FileIndex {
        await Task.detached(priority: .userInitiated) { scan(root: root, limit: limit) }.value
    }

    static func scan(root: URL, limit: Int) -> FileIndex {
        let root = root.standardizedFileURL
        let keys: [URLResourceKey] = [.isRegularFileKey]
        guard let enumerator = FileManager.default.enumerator(
            at: root,
            includingPropertiesForKeys: keys,
            options: [.skipsHiddenFiles, .skipsPackageDescendants]
        ) else { return FileIndex(root: root, relativePaths: [], isTruncated: false) }
        var paths: [String] = []
        let prefixLength = root.path.count + 1
        for case let url as URL in enumerator {
            guard (try? url.resourceValues(forKeys: Set(keys)).isRegularFile) == true else { continue }
            if paths.count == limit { return FileIndex(root: root, relativePaths: paths, isTruncated: true) }
            paths.append(String(url.standardizedFileURL.path.dropFirst(prefixLength)))
        }
        return FileIndex(root: root, relativePaths: paths, isTruncated: false)
    }
}
