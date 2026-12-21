import AppKit
import EditorKit
import ThemeKit

/// A document window that hosts the editor view.
final class EditorWindowController: NSWindowController {
    private let engine: EditorEngine

    init(engine: EditorEngine) {
        self.engine = engine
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
        // Always tab, whatever the system "prefer tabs" setting says.
        window.tabbingMode = .preferred
        window.tabbingIdentifier = WindowLayout.tabbingIdentifier
        let split = EditorSplitViewController(
            editorView: engine.view,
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
        window.center()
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
        super.showWindow(sender)
        engine.focus()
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
    }
}

private enum WindowLayout {
    static let defaultFrame = NSRect(x: 0, y: 0, width: 760, height: 560)
    static let minimumSize = NSSize(width: 360, height: 240)
    static let tabbingIdentifier = "BrudTextDocumentWindow"
}
