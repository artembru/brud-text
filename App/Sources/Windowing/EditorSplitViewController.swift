import AppKit
import WorkspaceKit

/// Sidebar beside the editor. The sidebar shows only while a folder is open,
/// and its width follows the shared workspace so every window matches.
final class EditorSplitViewController: NSSplitViewController {
    private let workspace: Workspace
    private let sidebarItem: NSSplitViewItem

    init(editorView: NSView, workspace: Workspace) {
        self.workspace = workspace
        sidebarItem = NSSplitViewItem(sidebarWithViewController: SidebarViewController(workspace: workspace))
        super.init(nibName: nil, bundle: nil)
        let editor = NSViewController()
        editor.view = editorView
        sidebarItem.canCollapse = true
        sidebarItem.minimumThickness = SidebarSize.minimum
        sidebarItem.maximumThickness = SidebarSize.maximum
        addSplitViewItem(sidebarItem)
        addSplitViewItem(NSSplitViewItem(viewController: editor))
    }

    @available(*, unavailable)
    required init?(coder _: NSCoder) {
        nil
    }

    deinit {
        MainActor.assumeIsolated { workspace.removeObserver(self) }
    }

    override func viewDidLoad() {
        super.viewDidLoad()
        sidebarItem.isCollapsed = workspace.root == nil
        workspace.addObserver(self) { [weak self] change in self?.apply(change) }
    }

    override func viewDidAppear() {
        super.viewDidAppear()
        applyWidth()
    }

    /// File ▸ Folder commands work from the editor too: the sidebar acts on
    /// its selected item, which is the open file.
    override func supplementalTarget(forAction action: Selector, sender: Any?) -> Any? {
        let sidebar = sidebarItem.viewController
        if !sidebarItem.isCollapsed, sidebar.responds(to: action) { return sidebar }
        return super.supplementalTarget(forAction: action, sender: sender)
    }

    private func apply(_ change: WorkspaceChange) {
        switch change {
        case .folder:
            // No slide when the person asked the system for less motion.
            let collapsed = workspace.root == nil
            if NSWorkspace.shared.accessibilityDisplayShouldReduceMotion {
                sidebarItem.isCollapsed = collapsed
            } else {
                sidebarItem.animator().isCollapsed = collapsed
            }
            applyWidth()
        case .sidebarWidth:
            applyWidth()
        case .contents, .expansion, .selection:
            break
        }
    }

    private func applyWidth() {
        guard !sidebarItem.isCollapsed,
              abs(sidebarItem.viewController.view.frame.width - workspace.sidebarWidth) > 0.5
        else { return }
        splitView.setPosition(workspace.sidebarWidth, ofDividerAt: 0)
    }

    /// A drag of the divider in the front window becomes the shared width.
    override func splitViewDidResizeSubviews(_ notification: Notification) {
        super.splitViewDidResizeSubviews(notification)
        guard view.window?.isKeyWindow == true, !sidebarItem.isCollapsed,
              NSEvent.pressedMouseButtons != 0
        else { return }
        workspace.sidebarWidth = sidebarItem.viewController.view.frame.width
    }
}

private enum SidebarSize {
    static let minimum: CGFloat = 140
    static let maximum: CGFloat = 480
}
