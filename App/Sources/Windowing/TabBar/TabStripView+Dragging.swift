import AppKit
import ThemeKit

/// Dragging a tab: along the strip to reorder it, out of the strip to give it
/// a window, onto another window's strip to move it there.
extension TabStripView {
    /// Waits for the pointer to move far enough, then starts the drag. A tab
    /// in front of the others belongs to a window of its own, whose strip
    /// takes over: this one may be hidden since the click selected the tab.
    func trackDrag(of index: Int, from event: NSEvent) {
        guard tabWindows.indices.contains(index) else { return }
        let start = NSEvent.mouseLocation
        let dragged = tabWindows[index]
        let grab = convert(event.locationInWindow, from: nil).x - items[index].frame.minX
        while let next = NSApp.nextEvent(
            matching: [.leftMouseDragged, .leftMouseUp], until: .distantFuture, inMode: .eventTracking, dequeue: true
        ) {
            if next.type == .leftMouseUp { return }
            let now = NSEvent.mouseLocation
            guard hypot(now.x - start.x, now.y - start.y) > TabBarLayout.dragThreshold else { continue }
            (dragged.windowController as? EditorWindowController)?.tabStrip?.beginDrag(at: start, grab: grab)
            return
        }
    }

    /// Starts dragging this strip's own window as a tab.
    private func beginDrag(at start: NSPoint, grab: CGFloat) {
        reload()
        layoutSubtreeIfNeeded()
        guard let window, let index = tabWindows.firstIndex(of: window), items.indices.contains(index),
              let event = NSEvent.mouseEvent(
                  with: .leftMouseDragged,
                  location: window.convertPoint(fromScreen: start),
                  modifierFlags: [],
                  timestamp: ProcessInfo.processInfo.systemUptime,
                  windowNumber: window.windowNumber,
                  context: nil, eventNumber: 0, clickCount: 1, pressure: 1
              )
        else { return }
        let item = items[index]
        let pasteboardItem = NSPasteboardItem()
        pasteboardItem.setString("", forType: TabDrag.pasteboardType)
        let dragged = NSDraggingItem(pasteboardWriter: pasteboardItem)
        dragged.setDraggingFrame(item.frame, contents: item.dragImage())
        grabOffset = grab
        let session = beginDraggingSession(with: [dragged], event: event, source: self)
        // A tab dropped outside becomes a window there; it doesn't fly back.
        session.animatesToStartingPositionsOnCancelOrFail = false
        item.alphaValue = TabDragLayout.draggedAlpha
    }

    private var tabWidth: CGFloat { items.first?.frame.width ?? 0 }

    private func gap(atScreen point: NSPoint) -> Int {
        guard let window else { return items.count }
        let local = convert(window.convertPoint(fromScreen: point), from: nil)
        return TabDrag.gap(atOffset: local.x, tabWidth: tabWidth, count: items.count)
    }

    private func staysInWindow(_ point: NSPoint) -> Bool {
        guard let window else { return false }
        let strip = window.convertToScreen(convert(bounds, to: nil))
        return TabDrag.stayZone(strip: strip, window: window.frame).contains(point)
    }

    /// Marks where the tab would go; nothing where it already is.
    private func mark(gap: Int?) {
        guard let gap else { return marker.isHidden = true }
        marker.frame = NSRect(
            x: min(CGFloat(gap) * tabWidth, bounds.width - TabDragLayout.markerWidth),
            y: TabDragLayout.markerInset,
            width: TabDragLayout.markerWidth,
            height: bounds.height - 2 * TabDragLayout.markerInset
        )
        marker.isHidden = false
    }
}

extension TabStripView: NSDraggingSource {
    func draggingSession(
        _: NSDraggingSession, sourceOperationMaskFor context: NSDraggingContext
    ) -> NSDragOperation {
        context == .withinApplication ? .move : []
    }

    func ignoreModifierKeys(for _: NSDraggingSession) -> Bool { true }

    func draggingSession(_: NSDraggingSession, movedTo _: NSPoint) {
        guard let window, let index = tabWindows.firstIndex(of: window) else { return }
        let point = NSEvent.mouseLocation
        let gap = staysInWindow(point) ? gap(atScreen: point) : nil
        mark(gap: gap.flatMap { TabDrag.index(movingFrom: index, toGap: $0) == index ? nil : $0 })
    }

    func draggingSession(_ session: NSDraggingSession, endedAt _: NSPoint, operation: NSDragOperation) {
        mark(gap: nil)
        items.forEach { $0.alphaValue = 1 }
        // A strip that took the tab has moved it already.
        guard operation == [], !Self.wasCancelled, let window else { return }
        let point = session.draggingLocation
        if staysInWindow(point) { return TabMover.move(window, toGap: gap(atScreen: point), in: window) }
        guard let screen = NSScreen.screens.first(where: { $0.frame.contains(point) }) ?? window.screen else { return }
        TabMover.detach(window, to: TabDrag.detachedFrame(
            size: window.frame.size, pointer: point, grab: grabOffset, visible: screen.visibleFrame
        ))
    }

    /// Escape ends a drag while the button is still down, and looks the same
    /// as a drop that nothing accepted.
    private static var wasCancelled: Bool {
        NSEvent.pressedMouseButtons & 1 != 0
            || CGEventSource.keyState(.combinedSessionState, key: TabDragKey.escape)
    }
}

/// Tabs from other windows. The system asks the strip under the pointer.
extension TabStripView {
    private func draggedWindow(_ sender: NSDraggingInfo) -> NSWindow? {
        (sender.draggingSource as? TabStripView)?.window
    }

    override func draggingEntered(_ sender: NSDraggingInfo) -> NSDragOperation {
        draggingUpdated(sender)
    }

    override func draggingUpdated(_ sender: NSDraggingInfo) -> NSDragOperation {
        guard let dragged = draggedWindow(sender) else { return [] }
        // The strip the tab came from marks its own gaps, as the drag's source.
        if dragged !== window { mark(gap: gap(atScreen: NSEvent.mouseLocation)) }
        return .move
    }

    override func draggingExited(_: NSDraggingInfo?) {
        mark(gap: nil)
    }

    override func performDragOperation(_ sender: NSDraggingInfo) -> Bool {
        mark(gap: nil)
        guard let dragged = draggedWindow(sender), let window else { return false }
        let point = window.convertPoint(toScreen: sender.draggingLocation)
        TabMover.move(dragged, toGap: gap(atScreen: point), in: window)
        return true
    }
}

private enum TabDragKey {
    static let escape: CGKeyCode = 53
}
