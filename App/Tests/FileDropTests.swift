import AppKit
@testable import Brud_Text
import EditorKit
import Testing
import WorkspaceKit

/// A drag as the system describes it to a window or a view.
private final class FakeDrag: NSObject, NSDraggingInfo {
    let draggingPasteboard = NSPasteboard(name: .init("brud-drop-\(UUID().uuidString)"))
    let draggingDestinationWindow: NSWindow?
    var draggingSourceOperationMask: NSDragOperation = [.copy, .generic, .move]
    var draggingLocation = NSPoint(x: 300, y: 300)
    var draggedImageLocation = NSPoint.zero
    var draggedImage: NSImage?
    var draggingSource: Any?
    var draggingSequenceNumber = 1
    var draggingFormation = NSDraggingFormation.default
    var animatesToDestination = false
    var numberOfValidItemsForDrop = 1
    var springLoadingHighlight = NSSpringLoadingHighlight.none

    @MainActor init(_ objects: [NSPasteboardWriting], over window: NSWindow) {
        draggingDestinationWindow = window
        super.init()
        draggingPasteboard.clearContents()
        draggingPasteboard.writeObjects(objects)
    }

    func slideDraggedImage(to _: NSPoint) {}
    func resetSpringLoading() {}
    func enumerateDraggingItems(
        options _: NSDraggingItemEnumerationOptions, for _: NSView?, classes _: [AnyClass],
        searchOptions _: [NSPasteboard.ReadingOptionKey: Any],
        using _: (NSDraggingItem, Int, UnsafeMutablePointer<ObjCBool>) -> Void
    ) {}
}

@MainActor
@Suite(.serialized)
struct FileDropTests {
    private func folder() throws -> URL {
        let url = FileManager.default.temporaryDirectory.appending(path: "brud-drop-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
        return url
    }

    private func file(_ name: String, in folder: URL) throws -> URL {
        let url = folder.appending(path: name)
        try Data("text of \(name)\n".utf8).write(to: url)
        return url
    }

    private func window(of document: NSDocument) throws -> NSWindow {
        try #require(document.windowControllers.first?.window)
    }

    /// A shown document in a window of its own.
    private func open(_ url: URL) throws -> TextDocument {
        let document = try TextDocument(contentsOf: url, ofType: DocumentType.plainText)
        NSDocumentController.shared.addDocument(document)
        document.makeWindowControllers()
        let window = try window(of: document)
        window.tabbingMode = .disallowed
        window.makeKeyAndOrderFront(nil)
        window.tabbingMode = .preferred
        return document
    }

    private func closeAll(in folder: URL) {
        for document in NSDocumentController.shared.documents
            where document.fileURL?.path.contains(folder.lastPathComponent) == true
        {
            document.updateChangeCount(.changeCleared)
            document.close()
        }
        try? FileManager.default.removeItem(at: folder)
    }

    @Test(arguments: [EditorMode.source, .rich])
    func filesOverTheTextGoToTheWindowAndLeaveTheTextAlone(mode: EditorMode) async throws {
        let folder = try folder()
        defer { closeAll(in: folder) }
        let document = try open(file("target.md", in: folder))
        document.setEditorModeForTesting(mode)
        let window = try window(of: document)
        let text = try #require(textView(in: window))
        let controller = try #require(window.windowController as? EditorWindowController)
        let dropped = try file("dropped.md", in: folder)
        let drag = FakeDrag([dropped as NSURL], over: window)

        #expect(text.draggingEntered(drag) == .copy)
        #expect(controller.pane.showsDropHighlight)
        text.draggingExited(drag)
        #expect(!controller.pane.showsDropHighlight)
        #expect(text.draggingUpdated(drag) == .copy)
        #expect(text.prepareForDragOperation(drag))
        #expect(text.performDragOperation(drag))
        text.concludeDragOperation(drag)
        // The file opens once the drop is over.
        let documents = try #require(NSDocumentController.shared as? DocumentController)
        for _ in 0 ..< 100 where documents.existingDocument(for: dropped)?.windowControllers.isEmpty != false {
            try await Task.sleep(for: .milliseconds(20))
        }

        #expect(window.tabGroup?.windows.map(\.title) == ["target.md", "dropped.md"])
        #expect(!controller.pane.showsDropHighlight)
        #expect(document.currentText == "text of target.md\n")
        #expect(!document.isDocumentEdited)
    }

    @Test func draggedTextIsStillForTheTextView() throws {
        let folder = try folder()
        defer { closeAll(in: folder) }
        let document = try open(file("target.md", in: folder))
        let window = try window(of: document)
        let controller = try #require(window.windowController as? EditorWindowController)
        let drag = FakeDrag(["file:///tmp/not-a-file-drag.md" as NSString], over: window)
        _ = try #require(textView(in: window)).draggingEntered(drag)
        #expect(!controller.pane.showsDropHighlight)
        #expect(controller.draggingUpdated(drag) == [])
    }

    @Test func droppedFilesBecomeTabsOfThatWindowInOrder() async throws {
        let folder = try folder()
        defer { closeAll(in: folder) }
        let behind = try open(file("behind.md", in: folder))
        let front = try open(file("front.md", in: folder))
        let controller = try #require(window(of: behind).windowController as? EditorWindowController)
        let files = try [file("one.md", in: folder), file("two.txt", in: folder)]

        // The other window comes to the front while the files are opening.
        try window(of: front).makeKeyAndOrderFront(nil)
        await (NSDocumentController.shared as? DocumentController)?.open(files, asTabsOf: controller.window)

        #expect(try window(of: behind).tabGroup?.windows.map(\.title) == ["behind.md", "one.md", "two.txt"])
        #expect(try window(of: front).tabGroup?.windows.count ?? 1 == 1)
        #expect(behind.currentText == "text of behind.md\n")

        // Again: shown, not opened twice, wherever it is dropped.
        let count = NSDocumentController.shared.documents.count
        try await (NSDocumentController.shared as? DocumentController)?.open([files[0]], asTabsOf: window(of: front))
        #expect(NSDocumentController.shared.documents.count == count)
        #expect(try window(of: behind).tabGroup?.selectedWindow?.title == "one.md")
    }

    @Test func openingIsNeverAMove() {
        #expect(EditorWindowController.dropOperation(allowed: [.copy, .move, .generic]) == .copy)
        #expect(EditorWindowController.dropOperation(allowed: [.move, .generic]) == .generic)
        #expect(EditorWindowController.dropOperation(allowed: .move) == [])
    }
}
