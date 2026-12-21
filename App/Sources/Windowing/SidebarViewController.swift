import AppKit
import ThemeKit
import WorkspaceKit

/// The folder tree. It keeps no state: expansion, selection and width live in
/// the shared `Workspace`, and every window's sidebar mirrors it.
final class SidebarViewController: NSViewController {
    private let workspace: Workspace
    private let outlineView = NSOutlineView()
    /// Shown instead of a blank list when the open folder has nothing in it.
    private let emptyLabel = NSTextField(labelWithString: String(localized: "This folder is empty."))
    /// For the file actions extension.
    var outline: NSOutlineView { outlineView }
    var workspaceRoot: URL? { workspace.root?.url }
    /// Set while applying a change from the workspace, so the outline's own
    /// callbacks do not echo it back.
    private var isApplyingWorkspaceChange = false

    init(workspace: Workspace) {
        self.workspace = workspace
        super.init(nibName: nil, bundle: nil)
    }

    @available(*, unavailable)
    required init?(coder _: NSCoder) {
        nil
    }

    deinit {
        MainActor.assumeIsolated { workspace.removeObserver(self) }
    }

    override func loadView() {
        let column = NSTableColumn(identifier: SidebarLayout.column)
        outlineView.addTableColumn(column)
        outlineView.outlineTableColumn = column
        outlineView.headerView = nil
        outlineView.style = .sourceList
        outlineView.backgroundColor = ColorToken.background.color
        outlineView.rowSizeStyle = .default
        outlineView.dataSource = self
        outlineView.delegate = self
        outlineView.menu = Self.fileActionsMenu()

        let scrollView = NSScrollView()
        scrollView.documentView = outlineView
        scrollView.hasVerticalScroller = true
        scrollView.autohidesScrollers = true
        scrollView.drawsBackground = true
        scrollView.backgroundColor = ColorToken.background.color
        emptyLabel.textColor = ColorToken.ink3.color
        emptyLabel.alignment = .center
        emptyLabel.translatesAutoresizingMaskIntoConstraints = false
        scrollView.addSubview(emptyLabel)
        NSLayoutConstraint.activate([
            emptyLabel.centerXAnchor.constraint(equalTo: scrollView.centerXAnchor),
            emptyLabel.topAnchor.constraint(equalTo: scrollView.topAnchor, constant: SidebarLayout.emptyTop),
        ])
        view = scrollView
        workspace.addObserver(self) { [weak self] change in self?.apply(change) }
        apply(.folder)
    }

    private func apply(_ change: WorkspaceChange) {
        isApplyingWorkspaceChange = true
        defer { isApplyingWorkspaceChange = false }
        switch change {
        case .folder:
            outlineView.reloadData()
            restoreExpansion()
        case let .contents(folder):
            let item: Any? = folder == workspace.root?.url ? nil : workspace.root?.node(at: folder)
            outlineView.reloadItem(item, reloadChildren: true)
            restoreExpansion()
        case let .expansion(folder, isExpanded):
            guard let node = workspace.root?.node(at: folder) else { return }
            if isExpanded { outlineView.expandItem(node) } else { outlineView.collapseItem(node) }
        case .selection:
            selectCurrentFile()
        case .sidebarWidth:
            break // the window controller sizes the split view
        }
        emptyLabel.isHidden = workspace.root == nil || !children(of: nil).isEmpty
    }

    /// Shows a change made here at once, without waiting for the file watcher.
    func refresh(_ folder: URL) {
        workspace.refresh(folders: [folder])
    }

    /// Re-expands folders the workspace marks as open, parents before children.
    private func restoreExpansion() {
        for folder in workspace.expandedFolders.sorted(by: { $0.path.count < $1.path.count }) {
            if let node = workspace.root?.node(at: folder) { outlineView.expandItem(node) }
        }
        selectCurrentFile()
    }

    private func selectCurrentFile() {
        guard let file = workspace.selectedFile, let node = workspace.root?.node(at: file) else {
            outlineView.deselectAll(nil)
            return
        }
        let row = outlineView.row(forItem: node)
        if row >= 0 { outlineView.selectRowIndexes([row], byExtendingSelection: false) }
    }

    /// Selecting a file by click or keyboard opens it, as a tab in this window.
    private func openSelectedFile() {
        guard let node = outlineView.item(atRow: outlineView.selectedRow) as? FileNode, !node.isDirectory,
              node.url != workspace.selectedFile
        else { return }
        NSDocumentController.shared.openDocument(withContentsOf: node.url, display: true) { _, _, error in
            if let error { NSApp.presentError(error) }
        }
    }
}

extension SidebarViewController: NSOutlineViewDataSource {
    func outlineView(_: NSOutlineView, numberOfChildrenOfItem item: Any?) -> Int {
        children(of: item).count
    }

    func outlineView(_: NSOutlineView, child index: Int, ofItem item: Any?) -> Any {
        children(of: item)[index]
    }

    func outlineView(_: NSOutlineView, isItemExpandable item: Any) -> Bool {
        (item as? FileNode)?.isDirectory ?? false
    }

    private func children(of item: Any?) -> [FileNode] {
        ((item as? FileNode) ?? workspace.root)?.children() ?? []
    }
}

extension SidebarViewController: NSOutlineViewDelegate {
    func outlineView(_: NSOutlineView, rowViewForItem _: Any) -> NSTableRowView? {
        SelectionRowView()
    }

    func outlineView(_ outlineView: NSOutlineView, viewFor _: NSTableColumn?, item: Any) -> NSView? {
        guard let node = item as? FileNode else { return nil }
        let cell = outlineView.makeView(withIdentifier: SidebarLayout.cell, owner: self) as? NSTableCellView
            ?? makeCell()
        cell.textField?.stringValue = node.name
        cell.imageView?.image = NSImage(
            systemSymbolName: node.isDirectory ? "folder" : "doc.text",
            accessibilityDescription: nil
        )
        return cell
    }

    func outlineViewSelectionDidChange(_: Notification) {
        guard !isApplyingWorkspaceChange else { return }
        openSelectedFile()
    }

    func outlineViewItemDidExpand(_ notification: Notification) {
        guard !isApplyingWorkspaceChange, let node = notification.userInfo?["NSObject"] as? FileNode else { return }
        workspace.setExpanded(node.url, true)
    }

    func outlineViewItemDidCollapse(_ notification: Notification) {
        guard !isApplyingWorkspaceChange, let node = notification.userInfo?["NSObject"] as? FileNode else { return }
        workspace.setExpanded(node.url, false)
    }

    private func makeCell() -> NSTableCellView {
        let cell = NSTableCellView()
        cell.identifier = SidebarLayout.cell
        let image = NSImageView()
        image.contentTintColor = ColorToken.ink3.color
        let text = NSTextField(labelWithString: "")
        text.textColor = ColorToken.ink.color
        text.lineBreakMode = .byTruncatingMiddle
        for subview in [image, text] {
            subview.translatesAutoresizingMaskIntoConstraints = false
            cell.addSubview(subview)
        }
        cell.imageView = image
        cell.textField = text
        NSLayoutConstraint.activate([
            image.leadingAnchor.constraint(equalTo: cell.leadingAnchor, constant: 2),
            image.centerYAnchor.constraint(equalTo: cell.centerYAnchor),
            image.widthAnchor.constraint(equalToConstant: SidebarLayout.iconSize),
            text.leadingAnchor.constraint(equalTo: image.trailingAnchor, constant: 6),
            text.trailingAnchor.constraint(equalTo: cell.trailingAnchor, constant: -4),
            text.centerYAnchor.constraint(equalTo: cell.centerYAnchor),
        ])
        return cell
    }
}

private enum SidebarLayout {
    static let column = NSUserInterfaceItemIdentifier("name")
    static let cell = NSUserInterfaceItemIdentifier("fileCell")
    static let iconSize: CGFloat = 16
    static let emptyTop: CGFloat = 24
}
