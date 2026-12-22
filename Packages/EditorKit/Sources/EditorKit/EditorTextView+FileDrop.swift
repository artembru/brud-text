import AppKit

public extension NSPasteboard {
    /// Whether a drag carries files, as one from Finder does.
    var holdsFiles: Bool {
        canReadObject(forClasses: [NSURL.self], options: [.urlReadingFileURLsOnly: true])
    }
}

/// Files dragged over the text go to `fileDropDestination`. The system's text
/// view would insert their paths. Dragged text is still the text view's own.
extension EditorTextView {
    private func fileDestination(for sender: NSDraggingInfo?) -> NSDraggingDestination? {
        sender?.draggingPasteboard.holdsFiles == true ? fileDropDestination : nil
    }

    override func draggingEntered(_ sender: NSDraggingInfo) -> NSDragOperation {
        guard let destination = fileDestination(for: sender) else { return super.draggingEntered(sender) }
        return destination.draggingEntered?(sender) ?? []
    }

    override func draggingUpdated(_ sender: NSDraggingInfo) -> NSDragOperation {
        guard let destination = fileDestination(for: sender) else { return super.draggingUpdated(sender) }
        return destination.draggingUpdated?(sender) ?? []
    }

    override func draggingExited(_ sender: NSDraggingInfo?) {
        guard let destination = fileDestination(for: sender) else { return super.draggingExited(sender) }
        destination.draggingExited?(sender)
    }

    override func prepareForDragOperation(_ sender: NSDraggingInfo) -> Bool {
        guard let destination = fileDestination(for: sender) else { return super.prepareForDragOperation(sender) }
        return destination.prepareForDragOperation?(sender) ?? true
    }

    override func performDragOperation(_ sender: NSDraggingInfo) -> Bool {
        guard let destination = fileDestination(for: sender) else { return super.performDragOperation(sender) }
        return destination.performDragOperation?(sender) ?? false
    }

    override func concludeDragOperation(_ sender: NSDraggingInfo?) {
        guard let destination = fileDestination(for: sender) else { return super.concludeDragOperation(sender) }
        destination.concludeDragOperation?(sender)
    }
}
