import AppKit
import EditorKit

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
        window.tabbingMode = .preferred
        window.contentView = engine.view
        super.init(window: window)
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

    override func showWindow(_ sender: Any?) {
        super.showWindow(sender)
        engine.focus()
    }
}

private enum WindowLayout {
    static let defaultFrame = NSRect(x: 0, y: 0, width: 760, height: 560)
    static let minimumSize = NSSize(width: 360, height: 240)
}
