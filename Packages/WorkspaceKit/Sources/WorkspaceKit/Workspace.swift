import CoreGraphics
import Foundation

/// What changed in a workspace, so each sidebar updates only that.
public enum WorkspaceChange: Equatable, Sendable {
    case folder
    case contents(URL)
    case expansion(URL, isExpanded: Bool)
    case selection
    case sidebarWidth
}

/// The open folder and the sidebar state that every window shares: tree,
/// expanded folders, selection and width. Sidebar views hold no state of
/// their own, so switching tabs never shows a different sidebar.
@MainActor
public final class Workspace {
    public private(set) var root: FileNode?
    public private(set) var expandedFolders: Set<URL> = []
    public var selectedFile: URL? {
        didSet { if selectedFile != oldValue { notify(.selection) } }
    }

    public var sidebarWidth: CGFloat = WorkspaceDefaults.sidebarWidth {
        didSet { if sidebarWidth != oldValue { notify(.sidebarWidth) } }
    }

    private var observers: [ObjectIdentifier: (WorkspaceChange) -> Void] = [:]

    public init() {}

    public func open(folder: URL) {
        root = FileNode(url: folder, isDirectory: true)
        expandedFolders = []
        selectedFile = nil
        notify(.folder)
    }

    public func close() {
        root = nil
        expandedFolders = []
        notify(.folder)
    }

    public func setExpanded(_ folder: URL, _ isExpanded: Bool) {
        let folder = folder.standardizedFileURL
        let changed = isExpanded ? expandedFolders.insert(folder).inserted : expandedFolders.remove(folder) != nil
        if changed { notify(.expansion(folder, isExpanded: isExpanded)) }
    }

    /// Re-reads folders that changed on disk; folders never loaded are skipped.
    public func refresh(folders: [URL]) {
        for folder in Set(folders.map(\.standardizedFileURL)) {
            guard let node = root?.node(at: folder), node.loadedChildren != nil else { continue }
            node.reload()
            notify(.contents(node.url))
        }
    }

    /// Calls `handler` on every change until `removeObserver(_:)`; one
    /// handler per owner.
    public func addObserver(_ owner: AnyObject, handler: @escaping (WorkspaceChange) -> Void) {
        observers[ObjectIdentifier(owner)] = handler
    }

    public func removeObserver(_ owner: AnyObject) {
        observers[ObjectIdentifier(owner)] = nil
    }

    private func notify(_ change: WorkspaceChange) {
        for handler in observers.values { handler(change) }
    }
}

public enum WorkspaceDefaults {
    public static let sidebarWidth: CGFloat = 220
}
