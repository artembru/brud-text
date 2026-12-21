import AppKit

/// The engine's display settings (Settings window, Finder preview).
public extension TextViewEngine {
    var showsMinimap: Bool {
        get { container.showsMinimap }
        set { container.showsMinimap = newValue }
    }

    var isEditable: Bool {
        get { textView.isEditable }
        set { textView.isEditable = newValue }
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
