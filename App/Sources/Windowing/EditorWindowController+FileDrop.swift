import AppKit
import EditorKit
import WorkspaceKit

/// Files dropped anywhere on the window open as its tabs. The window passes
/// drags to its delegate, and the text view hands over the files it is given.
extension EditorWindowController: NSDraggingDestination {
    func acceptFileDrops(in window: NSWindow) {
        window.registerForDraggedTypes([.fileURL])
        engine.fileDropDestination = self
    }

    func draggingEntered(_ sender: NSDraggingInfo) -> NSDragOperation {
        draggingUpdated(sender)
    }

    func draggingUpdated(_ sender: NSDraggingInfo) -> NSDragOperation {
        let operation = sender.draggingPasteboard.holdsFiles
            ? Self.dropOperation(allowed: sender.draggingSourceOperationMask) : []
        pane.showsDropHighlight = operation != []
        return operation
    }

    func draggingExited(_: NSDraggingInfo?) {
        pane.showsDropHighlight = false
    }

    func performDragOperation(_ sender: NSDraggingInfo) -> Bool {
        pane.showsDropHighlight = false
        let urls = sender.draggingPasteboard.readObjects(
            forClasses: [NSURL.self], options: [.urlReadingFileURLsOnly: true]
        ) as? [URL] ?? []
        guard !urls.isEmpty else { return false }
        // After the drop has ended: an error message would hold up Finder.
        Task { await openDropped(DroppedItems(urls: urls)) }
        return true
    }

    /// Opening never moves a file, whatever keys are held.
    static func dropOperation(allowed: NSDragOperation) -> NSDragOperation {
        [.copy, .generic, .link].first { allowed.contains($0) } ?? []
    }

    func openDropped(_ items: DroppedItems) async {
        NSApp.activate()
        window?.makeKeyAndOrderFront(nil)
        if let folder = items.folder { WorkspaceController.shared.open(folder: folder) }
        guard let controller = NSDocumentController.shared as? DocumentController else { return }
        await controller.open(items.files, asTabsOf: window)
    }
}
