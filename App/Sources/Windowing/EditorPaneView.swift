import AppKit
import ThemeKit

/// The editor with the status bar under it.
final class EditorPaneView: NSView {
    private let statusBar: NSView
    private var editorBottom: NSLayoutConstraint?
    private let dropHighlight = DropHighlightView()

    init(editor: NSView, statusBar: NSView) {
        self.statusBar = statusBar
        super.init(frame: .zero)
        dropHighlight.isHidden = true
        for view in [editor, statusBar, dropHighlight] {
            view.translatesAutoresizingMaskIntoConstraints = false
            addSubview(view)
        }
        NSLayoutConstraint.activate([
            editor.topAnchor.constraint(equalTo: topAnchor),
            editor.leadingAnchor.constraint(equalTo: leadingAnchor),
            editor.trailingAnchor.constraint(equalTo: trailingAnchor),
            editor.bottomAnchor.constraint(equalTo: statusBar.topAnchor),
            statusBar.leadingAnchor.constraint(equalTo: leadingAnchor),
            statusBar.trailingAnchor.constraint(equalTo: trailingAnchor),
            statusBar.bottomAnchor.constraint(equalTo: bottomAnchor),
            dropHighlight.topAnchor.constraint(equalTo: topAnchor),
            dropHighlight.leadingAnchor.constraint(equalTo: leadingAnchor),
            dropHighlight.trailingAnchor.constraint(equalTo: trailingAnchor),
            dropHighlight.bottomAnchor.constraint(equalTo: bottomAnchor),
        ])
        editorBottom = editor.bottomAnchor.constraint(equalTo: bottomAnchor)
    }

    @available(*, unavailable)
    required init?(coder _: NSCoder) {
        nil
    }

    /// Set while files that would open here are dragged over the window.
    var showsDropHighlight: Bool {
        get { !dropHighlight.isHidden }
        set { dropHighlight.isHidden = !newValue }
    }

    var showsStatusBar = true {
        didSet {
            statusBar.isHidden = !showsStatusBar
            // A hidden bar gives its height back to the text.
            editorBottom?.isActive = !showsStatusBar
        }
    }
}

/// A thin outline over the editor; clicks and drags pass through it.
private final class DropHighlightView: NSView {
    override func hitTest(_: NSPoint) -> NSView? { nil }

    override func draw(_: NSRect) {
        let outline = NSBezierPath(
            roundedRect: bounds.insetBy(dx: DropHighlightLayout.inset, dy: DropHighlightLayout.inset),
            xRadius: DropHighlightLayout.cornerRadius,
            yRadius: DropHighlightLayout.cornerRadius
        )
        outline.lineWidth = DropHighlightLayout.lineWidth
        ColorToken.ink3.color.setStroke()
        outline.stroke()
    }
}

private enum DropHighlightLayout {
    static let inset: CGFloat = 4
    static let cornerRadius: CGFloat = 6
    static let lineWidth: CGFloat = 2
}
