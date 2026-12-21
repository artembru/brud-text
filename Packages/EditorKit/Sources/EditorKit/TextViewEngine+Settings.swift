import AppKit

/// The engine's display settings (Settings window, Finder preview).
public extension TextViewEngine {
    var showsMinimap: Bool {
        get { container.showsMinimap }
        set { container.showsMinimap = newValue }
    }

    /// False makes a view for looking only (the Finder preview): no caret,
    /// no selection, no drag handles or checkbox clicks, and rich mode
    /// hides markers on every line.
    var isEditable: Bool {
        get { textView.isEditable }
        set {
            textView.isEditable = newValue
            textView.isSelectable = newValue
            updateDragHandle()
            highlightVisibleText()
        }
    }

    var documentFolder: URL? {
        get { richMode.images.documentFolder }
        set { richMode.images.documentFolder = newValue }
    }

    var showsLineNumbers: Bool {
        get { mode == .rich ? rulersVisibleInSource : scrollView.rulersVisible }
        set {
            rulersVisibleInSource = newValue
            if mode == .source { scrollView.rulersVisible = newValue }
        }
    }

    var wrapsLines: Bool {
        get { textView.wrapsLines }
        set { textView.wrapsLines = newValue }
    }

    var indentUnit: String {
        get { textView.indentUnit }
        set { textView.indentUnit = newValue }
    }

    var lineEnding: String {
        get { textView.lineEnding }
        set { textView.lineEnding = newValue }
    }
}
