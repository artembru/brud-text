import AppKit
import WorkspaceKit

/// New file, new folder, rename, move to Trash, reveal in Finder and copy
/// path: from the sidebar's context menu, and from File ▸ Folder when the
/// sidebar has focus.
extension SidebarViewController {
    static func fileActionsMenu() -> NSMenu {
        let menu = NSMenu(title: String(localized: "Folder"))
        let entries: [(String, Selector)] = [
            (String(localized: "New File"), #selector(newFileInFolder(_:))),
            (String(localized: "New Folder"), #selector(newFolderInFolder(_:))),
            (String(localized: "Rename…"), #selector(renameItem(_:))),
            (String(localized: "Move to Trash"), #selector(moveItemToTrash(_:))),
            (String(localized: "Reveal in Finder"), #selector(revealItemInFinder(_:))),
            (String(localized: "Copy Path"), #selector(copyItemPath(_:))),
        ]
        for (index, entry) in entries.enumerated() {
            if index == 2 || index == 4 { menu.addItem(.separator()) }
            menu.addItem(NSMenuItem(title: entry.0, action: entry.1, keyEquivalent: ""))
        }
        return menu
    }

    /// The row the context menu was opened on, else the selected row.
    private var targetNode: FileNode? {
        let row = outline.clickedRow >= 0 ? outline.clickedRow : outline.selectedRow
        return row >= 0 ? outline.item(atRow: row) as? FileNode : nil
    }

    /// New items go into the target folder, or beside the target file.
    private var targetFolder: URL? {
        guard let node = targetNode else { return workspaceRoot }
        return node.isDirectory ? node.url : node.url.deletingLastPathComponent()
    }

    @objc func newFileInFolder(_: Any?) {
        guard let folder = targetFolder else { return }
        perform { () throws(FileOperationError) in
            let file = try FileOperations.createFile(in: folder)
            refresh(folder)
            NSDocumentController.shared.openDocument(withContentsOf: file, display: true) { _, _, error in
                if let error { NSApp.presentError(error) }
            }
        }
    }

    @objc func newFolderInFolder(_: Any?) {
        guard let folder = targetFolder else { return }
        perform { () throws(FileOperationError) in
            _ = try FileOperations.createFolder(in: folder)
            refresh(folder)
        }
    }

    @objc func renameItem(_: Any?) {
        guard let node = targetNode, let window = view.window else { return }
        let alert = NSAlert()
        alert.messageText = String(localized: "Rename “\(node.name)”")
        let field = NSTextField(string: node.name)
        field.frame = NSRect(x: 0, y: 0, width: 260, height: 24)
        alert.accessoryView = field
        alert.addButton(withTitle: String(localized: "Rename"))
        alert.addButton(withTitle: String(localized: "Cancel"))
        alert.window.initialFirstResponder = field
        alert.beginSheetModal(for: window) { [weak self] response in
            self?.finishRename(of: node, response: response, newName: field.stringValue)
        }
        // Select the name without its extension, as Finder does.
        let base = ((node.name as NSString).deletingPathExtension as NSString).length
        DispatchQueue.main.async { field.currentEditor()?.selectedRange = NSRange(location: 0, length: base) }
    }

    private func finishRename(of node: FileNode, response: NSApplication.ModalResponse, newName: String) {
        guard response == .alertFirstButtonReturn else { return }
        perform { () throws(FileOperationError) in
            // An open document follows the rename by itself (file presenters).
            _ = try FileOperations.rename(node.url, to: newName)
            refresh(node.url.deletingLastPathComponent())
        }
    }

    /// No confirmation: the Trash keeps the item, as in Finder.
    @objc func moveItemToTrash(_: Any?) {
        guard let node = targetNode else { return }
        perform { () throws(FileOperationError) in
            try FileOperations.moveToTrash(node.url)
            refresh(node.url.deletingLastPathComponent())
        }
    }

    @objc func revealItemInFinder(_: Any?) {
        guard let url = targetNode?.url ?? workspaceRoot else { return }
        NSWorkspace.shared.activateFileViewerSelecting([url])
    }

    @objc func copyItemPath(_: Any?) {
        guard let url = targetNode?.url ?? workspaceRoot else { return }
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(url.path, forType: .string)
    }

    @objc func validateMenuItem(_ menuItem: NSMenuItem) -> Bool {
        switch menuItem.action {
        case #selector(renameItem(_:)), #selector(moveItemToTrash(_:)):
            targetNode != nil
        default:
            workspaceRoot != nil
        }
    }

    private func perform(_ action: () throws(FileOperationError) -> Void) {
        do {
            try action()
        } catch {
            if let window = view.window { NSAlert(error: error).beginSheetModal(for: window) }
        }
    }
}
