import AppKit

/// The editor with the status bar under it.
final class EditorPaneView: NSView {
    private let statusBar: NSView
    private var editorBottom: NSLayoutConstraint?

    init(editor: NSView, statusBar: NSView) {
        self.statusBar = statusBar
        super.init(frame: .zero)
        for view in [editor, statusBar] {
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
        ])
        editorBottom = editor.bottomAnchor.constraint(equalTo: bottomAnchor)
    }

    @available(*, unavailable)
    required init?(coder _: NSCoder) {
        nil
    }

    var showsStatusBar = true {
        didSet {
            statusBar.isHidden = !showsStatusBar
            // A hidden bar gives its height back to the text.
            editorBottom?.isActive = !showsStatusBar
        }
    }
}
