import AppKit
import EditorKit
import ThemeKit

/// A document window that hosts the editor view.
final class EditorWindowController: NSWindowController {
    let engine: EditorEngine
    private(set) var tabStrip: TabStripView?
    private let titleBarSwitch = TitleBarSwitch()

    let pane: EditorPaneView
    /// The window a new document opens in as a tab; nil for the front one.
    weak var tabNeighbour: NSWindow?

    /// The Syntax Colors setting, shown by the title-bar switch for code.
    var usesSyntaxColors = true {
        didSet { updateTitleBarSwitch() }
    }

    init(engine: EditorEngine, statusBar: NSView) {
        self.engine = engine
        pane = EditorPaneView(editor: engine.view, statusBar: statusBar)
        let window = NSWindow(
            contentRect: WindowLayout.defaultFrame,
            styleMask: [.titled, .closable, .miniaturizable, .resizable],
            backing: .buffered,
            defer: false
        )
        window.minSize = WindowLayout.minimumSize
        // One surface: the title bar takes the editor's background instead
        // of a separate grey bar (the brand is monochrome, no chrome colour).
        window.titlebarAppearsTransparent = true
        window.backgroundColor = ColorToken.background.color
        window.titlebarSeparatorStyle = .none
        // An empty compact toolbar makes the title bar row a little taller,
        // with the window buttons centred in it; the tabs live in that row.
        window.toolbar = NSToolbar(identifier: WindowLayout.toolbarIdentifier)
        window.toolbarStyle = .unifiedCompact
        window.titleVisibility = .hidden
        // Always tab, whatever the system "prefer tabs" setting says.
        window.tabbingMode = .preferred
        window.tabbingIdentifier = WindowLayout.tabbingIdentifier
        let split = EditorSplitViewController(
            editorView: pane,
            workspace: WorkspaceController.shared.workspace
        )
        split.view.frame = WindowLayout.defaultFrame
        window.contentViewController = split
        window.setContentSize(WindowLayout.defaultFrame.size)
        // The session restores tabs; system window restoration would open
        // every document a second time after a crash.
        window.isRestorable = false
        super.init(window: window)
        window.delegate = self
        shouldCascadeWindows = true
        window.centerOnScreen()
        installTabStrip(in: window)
        acceptFileDrops(in: window)
    }

    /// Puts the tab strip in the title bar row, after the window buttons.
    private func installTabStrip(in window: NSWindow) {
        guard let closeButton = window.standardWindowButton(.closeButton),
              let titlebar = closeButton.superview
        else { return }
        let strip = TabStripView(window: window)
        strip.translatesAutoresizingMaskIntoConstraints = false
        titlebar.addSubview(strip)
        titleBarSwitch.translatesAutoresizingMaskIntoConstraints = false
        titlebar.addSubview(titleBarSwitch)
        NSLayoutConstraint.activate([
            titleBarSwitch.trailingAnchor.constraint(equalTo: titlebar.trailingAnchor, constant: -8),
            titleBarSwitch.centerYAnchor.constraint(equalTo: closeButton.centerYAnchor),
            // Without a height the view is zero tall: its buttons still draw,
            // but clicks fall through to the window frame.
            titleBarSwitch.heightAnchor.constraint(equalToConstant: TitleBarSwitchLayout.target),
            strip.leadingAnchor.constraint(equalTo: titlebar.leadingAnchor, constant: TabBarLayout.leadingInset),
            strip.trailingAnchor.constraint(equalTo: titleBarSwitch.leadingAnchor, constant: -8),
            // Level with the window buttons, at the row's own height.
            strip.centerYAnchor.constraint(equalTo: closeButton.centerYAnchor),
            strip.heightAnchor.constraint(equalToConstant: TabBarLayout.height),
        ])
        tabStrip = strip
        strip.observeTabGroup()
        titleBarSwitch.onToggle = { [weak self] purpose, isOn in
            switch purpose {
            case .livePreview: self?.engine.mode = isOn ? .rich : .source
            case .syntaxColors: SettingsController.shared.settings.usesSyntaxColors = isOn
            }
        }
        engine.onModeChange = { [weak self] in self?.updateTitleBarSwitch() }
        updateTitleBarSwitch()
    }

    private func updateTitleBarSwitch() {
        if engine.isRichModeAvailable {
            titleBarSwitch.update(purpose: .livePreview, isOn: engine.mode == .rich)
        } else {
            titleBarSwitch.update(purpose: engine.isHighlighting ? .syntaxColors : nil, isOn: usesSyntaxColors)
        }
    }

    /// Posted on the next pass of the run loop: a new window joins its tab
    /// group only after it becomes key.
    private func tabsChanged() {
        DispatchQueue.main.async {
            NotificationCenter.default.post(name: .editorTabsChanged, object: nil)
        }
    }

    override func synchronizeWindowTitleWithDocumentName() {
        super.synchronizeWindowTitleWithDocumentName()
        tabsChanged()
    }

    @available(*, unavailable)
    required init?(coder _: NSCoder) {
        nil
    }

    override func windowDidLoad() {
        super.windowDidLoad()
        engine.focus()
    }

    /// New Tab and the tab bar's "+" button. The new document's window joins
    /// this tab group because every document window prefers tabbing.
    override func newWindowForTab(_ sender: Any?) {
        NSDocumentController.shared.newDocument(sender)
    }

    override func showWindow(_ sender: Any?) {
        joinFrontTabGroup()
        super.showWindow(sender)
        engine.focus()
    }

    /// A new document opens as a tab of the front document window, or of
    /// the one its file was dropped on. The system
    /// does this only while the app is active, so it is done here explicitly.
    private func joinFrontTabGroup() {
        guard let window, !window.isVisible else { return }
        // A closed window has no document any more.
        let neighbour = tabNeighbour?.windowController?.document == nil ? nil : tabNeighbour
        let front = neighbour ?? NSApp.orderedWindows.first {
            $0 !== window && $0.isVisible && $0.windowController is EditorWindowController
        }
        front?.addTabbedWindow(window, ordered: .above)
    }
}

extension EditorWindowController: NSWindowDelegate {
    /// The text view registers edits with the window's undo manager. Handing it
    /// the document's lets NSDocument track unsaved changes, so closing an
    /// edited window asks to save instead of dropping the text.
    func windowWillReturnUndoManager(_: NSWindow) -> UndoManager? {
        document?.undoManager
    }

    /// The sidebar highlights the file of the tab in front.
    func windowDidBecomeKey(_: Notification) {
        WorkspaceController.shared.workspace.selectedFile = (document as? NSDocument)?.fileURL
        tabsChanged()
    }

    func windowWillClose(_: Notification) {
        tabsChanged()
    }
}

private enum WindowLayout {
    static let defaultFrame = NSRect(x: 0, y: 0, width: 760, height: 560)
    static let minimumSize = NSSize(width: 360, height: 240)
    static let tabbingIdentifier = "BrudTextDocumentWindow"
    static let toolbarIdentifier = "BrudTextTitleBar"
}
