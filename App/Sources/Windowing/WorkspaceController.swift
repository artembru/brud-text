import AppKit
import WorkspaceKit

/// Owns the one workspace every window's sidebar shows, and the watcher that
/// keeps its tree in step with the disk.
@MainActor
final class WorkspaceController {
    static let shared = WorkspaceController()

    let workspace = Workspace()
    private var watcher: FolderWatcher?

    var folder: URL? { workspace.root?.url }

    func open(folder: URL) {
        watcher?.stop()
        workspace.open(folder: folder)
        watcher = FolderWatcher(folder: folder) { [weak self] changed in
            self?.workspace.refresh(folders: changed)
        }
        SessionController.shared.scheduleSave()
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
