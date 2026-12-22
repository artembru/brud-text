import AppKit

/// What the engine does for the window around it.
public extension TextViewEngine {
    var fileDropDestination: NSDraggingDestination? {
        get { textView.fileDropDestination }
        set { textView.fileDropDestination = newValue }
    }

    func keepFirstVisibleLine(during change: () -> Void) {
        let width = textView.frame.width
        let anchor = visibleLines()?.location ?? 0
        change()
        // At the same width nothing wraps anew, and the text stays put.
        if textView.frame.width != width { scrollToLine(at: anchor) }
    }
}
