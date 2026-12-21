import AppKit
import WorkspaceKit

/// Owns the one workspace every window's sidebar shows, and the watcher that
/// keeps its tree in step with the disk.
@MainActor
final class WorkspaceController {
    static let shared = WorkspaceController()

    let workspace = Workspace()
    private var watcher: FolderWatcher?
    private(set) var index: FileIndex?
    private lazy var quickOpenPanel = QuickOpenPanel()

    var folder: URL? { workspace.root?.url }

    func open(folder: URL) {
        watcher?.stop()
        workspace.open(folder: folder)
        watcher = FolderWatcher(folder: folder) { [weak self] changed in
            self?.workspace.refresh(folders: changed)
            self?.rebuildIndex()
        }
        rebuildIndex()
        SessionController.shared.scheduleSave()
    }

    /// Rebuilds the quick-open index in the background; the result is kept
    /// only if the same folder is still open.
    private func rebuildIndex() {
        guard let folder else { return }
        Task {
            let fresh = await FileIndex.build(root: folder)
            if fresh.root == self.folder?.standardizedFileURL { index = fresh }
        }
    }

    /// File ▸ Quick Open…
    func showQuickOpen() {
        guard let index else { return }
        quickOpenPanel.show(index: index, over: NSApp.keyWindow ?? NSApp.mainWindow)
    }

    /// File ▸ Open Folder…
    func chooseFolder() {
        let panel = NSOpenPanel()
        panel.canChooseDirectories = true
        panel.canChooseFiles = false
        panel.prompt = String(localized: "Open Folder")
        guard panel.runModal() == .OK, let folder = panel.url else { return }
        open(folder: folder)
    }
}
