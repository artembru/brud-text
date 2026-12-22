import AppKit
@testable import Brud_Text
import Testing
import WorkspaceKit

struct TabDragDecisionTests {
    @Test(arguments: [(-50, 0), (40, 0), (60, 1), (140, 1), (160, 2), (290, 3), (900, 3)])
    func aTabGoesToTheNearestGap(position: Int, gap: Int) {
        #expect(TabDrag.gap(atOffset: CGFloat(position), tabWidth: 100, count: 3) == gap)
    }

    @Test func droppingInTheGapsBesideATabLeavesItThere() {
        #expect((0 ... 4).map { TabDrag.index(movingFrom: 1, toGap: $0) } == [0, 1, 1, 2, 3])
    }

    @Test func onlyAClearMoveUpOrDownLeavesTheWindow() {
        let window = NSRect(x: 100, y: 100, width: 700, height: 500)
        let zone = TabDrag.stayZone(strip: NSRect(x: 178, y: 560, width: 500, height: 40), window: window)
        for stays in [NSPoint(x: 110, y: 580), NSPoint(x: 790, y: 580), NSPoint(x: 400, y: 545)] {
            #expect(zone.contains(stays))
        }
        for leaves in [NSPoint(x: 400, y: 530), NSPoint(x: 400, y: 630), NSPoint(x: 90, y: 580)] {
            #expect(!zone.contains(leaves))
        }
    }

    @Test func aNewWindowHasItsTabUnderThePointerAndKeepsItsSize() {
        let visible = NSRect(x: 0, y: 0, width: 2000, height: 1200)
        let frame = TabDrag.detachedFrame(
            size: NSSize(width: 700, height: 500), pointer: NSPoint(x: 900, y: 900), grab: 30, visible: visible
        )
        #expect(frame.size == NSSize(width: 700, height: 500))
        #expect(frame.minX + TabBarLayout.leadingInset + 30 == 900)
        #expect(frame.maxY - TabBarLayout.height / 2 == 900)
    }

    /// The second screen lies left of and below the first.
    @Test(arguments: [NSPoint(x: -1500, y: -700), NSPoint(x: -1, y: 299), NSPoint(x: -700, y: -200)])
    func aNewWindowIsFullyOnTheScreen(pointer: NSPoint) {
        let visible = NSRect(x: -1500, y: -700, width: 1500, height: 1000)
        for size in [NSSize(width: 700, height: 500), NSSize(width: 3000, height: 2000)] {
            let frame = TabDrag.detachedFrame(size: size, pointer: pointer, grab: 90, visible: visible)
            #expect(visible.contains(frame))
        }
    }
}

/// Moves real windows, as the end of a drag does.
@MainActor
@Suite(.serialized)
struct TabMoverTests {
    private func note(_ text: String, besides window: NSWindow? = nil) throws -> (TextDocument, NSWindow) {
        let document = TextDocument()
        NSDocumentController.shared.addDocument(document)
        document.makeWindowControllers()
        document.editor?.text = text
        document.updateChangeCount(.changeDone)
        let moved = try #require(document.windowControllers.first?.window)
        window?.tabGroup?.windows.last?.addTabbedWindow(moved, ordered: .above)
        if window == nil { moved.tabbingMode = .disallowed }
        moved.makeKeyAndOrderFront(nil)
        moved.tabbingMode = .preferred
        return (document, moved)
    }

    private func close(_ documents: [TextDocument]) {
        for document in documents {
            document.updateChangeCount(.changeCleared)
            document.close()
        }
    }

    private let frame = NSRect(x: 60, y: 80, width: 700, height: 500)

    @Test func aDraggedOutDraftKeepsEverythingAndSurvivesTheSession() throws {
        let (first, firstWindow) = try note("first")
        let longText = "# Draft\n\n" + String(repeating: "a line\n\n", count: 300)
        let (draft, window) = try note(longText, besides: firstWindow)
        let (third, thirdWindow) = try note("third", besides: firstWindow)
        defer { close([first, draft, third]) }
        #expect(firstWindow.tabGroup?.windows.count == 3)
        let draftView = try #require(textView(in: window))
        draft.setEditorModeForTesting(.rich)
        draftView.insertText("typed ", replacementRange: NSRange(location: 9, length: 0))
        draft.editor?.selectedRange = NSRange(location: 1200, length: 7)
        window.setFrame(frame, display: true)
        let text = draft.currentText
        let id = draft.sessionID
        let scroll = draftView.visibleRect.origin

        TabMover.detach(window, to: NSRect(x: 100, y: 90, width: 700, height: 500))

        #expect(window.tabGroup?.windows.count ?? 1 == 1)
        #expect(firstWindow.tabGroup?.windows == [firstWindow, thirdWindow])
        #expect(firstWindow.tabGroup?.selectedWindow === thirdWindow) // the tab that was to its right
        #expect(window.isVisible)
        #expect(window.frame == NSRect(x: 100, y: 90, width: 700, height: 500))
        #expect(window.tabbingMode == .preferred)
        #expect(draft.windowControllers.first?.window === window)
        #expect(draft.currentText == text)
        #expect(draft.isDocumentEdited)
        #expect(draft.sessionID == id)
        #expect(draft.editorModeForTesting == .rich)
        #expect(draft.editor?.selectedRange == NSRange(location: 1200, length: 7))
        #expect(draftView.visibleRect.origin == scroll)

        let folder = FileManager.default.temporaryDirectory.appending(path: "brud-detach-\(UUID().uuidString)")
        defer { try? FileManager.default.removeItem(at: folder) }
        let controller = SessionController(store: SessionStore(folder: folder))
        #expect(controller.saveNow())
        #expect(draftView.undoManager?.canUndo == true)
        draftView.undoManager?.undo()
        #expect(!draft.currentText.contains("typed "))
        close([first, draft, third])

        #expect(controller.restore())
        let restored = NSDocumentController.shared.documents.compactMap { $0 as? TextDocument }
            .filter { [id, first.sessionID, third.sessionID].contains($0.sessionID) }
        defer { close(restored) }
        #expect(restored.count == 3)
        let again = try #require(restored.first { $0.sessionID == id })
        #expect(again.currentText == text)
        #expect(again.isDocumentEdited)
    }

    @Test(arguments: [(0, 0), (1, 1), (2, 2)])
    func aTabMovesToAnotherWindowWhereItIsDropped(gap: Int, index: Int) throws {
        let (first, firstWindow) = try note("first")
        let (second, secondWindow) = try note("second", besides: firstWindow)
        let (only, onlyWindow) = try note("only tab of its window")
        defer { close([first, second, only]) }
        #expect(onlyWindow.tabGroup?.windows.count ?? 1 == 1)

        TabMover.move(onlyWindow, toGap: gap, in: secondWindow)

        let tabs = try #require(firstWindow.tabGroup?.windows)
        #expect(tabs.count == 3)
        #expect(tabs.firstIndex(of: onlyWindow) == index)
        #expect(firstWindow.tabGroup?.selectedWindow === onlyWindow)
        #expect(only.currentText == "only tab of its window")
        #expect(only.isDocumentEdited)
    }

    @Test func aTabMovesOntoAWindowWithOneTab() throws {
        let (first, firstWindow) = try note("first")
        let (second, secondWindow) = try note("second", besides: firstWindow)
        let (lone, loneWindow) = try note("lone")
        defer { close([first, second, lone]) }
        TabMover.move(secondWindow, toGap: 0, in: loneWindow)
        #expect(loneWindow.tabGroup?.windows == [secondWindow, loneWindow])
        #expect(firstWindow.tabGroup?.windows.count ?? 1 == 1)
        #expect(firstWindow.isVisible)
    }

    @Test func aTabIsReorderedInItsOwnWindow() throws {
        let (first, firstWindow) = try note("first")
        let (second, secondWindow) = try note("second", besides: firstWindow)
        let (third, thirdWindow) = try note("third", besides: firstWindow)
        defer { close([first, second, third]) }
        TabMover.move(firstWindow, toGap: 3, in: firstWindow)
        #expect(firstWindow.tabGroup?.windows == [secondWindow, thirdWindow, firstWindow])
        TabMover.move(firstWindow, toGap: 2, in: firstWindow) // where it is
        #expect(firstWindow.tabGroup?.windows == [secondWindow, thirdWindow, firstWindow])
    }

    @Test func aWindowsOnlyTabStaysWhenDraggedOut() throws {
        let (only, window) = try note("only")
        defer { close([only]) }
        let before = window.frame
        TabMover.detach(window, to: frame)
        #expect(window.frame == before)
        #expect(window.isVisible)
    }
}

/// The text view of a document window.
@MainActor
func textView(in window: NSWindow) -> NSTextView? {
    func find(_ view: NSView) -> NSTextView? {
        if let found = view as? NSTextView { return found }
        return view.subviews.lazy.compactMap(find).first
    }
    return window.contentView.flatMap(find)
}
