import Foundation

/// What a drop from Finder asks for: files to open as tabs and at most one
/// folder for the sidebar, which shows one at a time.
public struct DroppedItems: Equatable, Sendable {
    /// In the order they were dropped, each once.
    public let files: [URL]
    /// The first folder dropped.
    public let folder: URL?

    public init(urls: [URL]) {
        var files: [URL] = []
        var folder: URL?
        // One file can come under two spellings: /tmp is a link to /private/tmp.
        var seen: Set<URL> = []
        for url in urls {
            // Finder hands over an alias itself, not what it points to.
            let url = (try? URL(resolvingAliasFileAt: url)) ?? url
            if Self.isFolder(url) {
                folder = folder ?? url
            } else if seen.insert(url.resolvingSymlinksInPath()).inserted {
                files.append(url)
            }
        }
        self.files = files
        self.folder = folder
    }

    /// Finder shows a package (an app, an .rtfd note) as one file.
    private static func isFolder(_ url: URL) -> Bool {
        let values = try? url.resourceValues(forKeys: [.isDirectoryKey, .isPackageKey])
        return values?.isDirectory == true && values?.isPackage != true
    }
}
