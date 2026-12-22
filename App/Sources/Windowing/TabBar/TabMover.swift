import AppKit

/// Moves a tab between windows. A tab is a window of its own, so the window
/// and its document move as they are: text, undo, selection and mode stay.
@MainActor
enum TabMover {
    /// Moves `window` into the tabs of `target`, which may be its own group.
    static func move(_ window: NSWindow, toGap gap: Int, in target: NSWindow) {
        let tabs = target.tabGroup?.windows ?? [target]
        if let from = tabs.firstIndex(of: window) {
            let index = TabDrag.index(movingFrom: from, toGap: gap)
            guard index != from, let group = target.tabGroup else { return }
            group.removeWindow(window)
            group.insertWindow(window, at: index)
        } else {
            leaveGroup(window)
            keepingText(of: window) {
                if gap < tabs.count {
                    tabs[gap].addTabbedWindow(window, ordered: .below)
                } else {
                    tabs.last?.addTabbedWindow(window, ordered: .above)
                }
            }
        }
        finish(window)
    }

    /// Gives a tab its own window. Does nothing to a window's only tab.
    static func detach(_ window: NSWindow, to frame: NSRect) {
        guard (window.tabGroup?.windows.count ?? 1) > 1 else { return }
        leaveGroup(window)
        // Otherwise the system puts the window back in the group when it is shown.
        let tabbingMode = window.tabbingMode
        window.tabbingMode = .disallowed
        keepingText(of: window) { window.setFrame(frame, display: true) }
        window.makeKeyAndOrderFront(nil)
        window.tabbingMode = tabbingMode
        finish(window)
    }

    /// Takes the window out of its group and shows the tab beside it there.
    private static func leaveGroup(_ window: NSWindow) {
        guard let group = window.tabGroup, let index = group.windows.firstIndex(of: window),
              group.windows.count > 1
        else { return }
        let neighbour = index + 1 < group.windows.count ? group.windows[index + 1] : group.windows[index - 1]
        group.selectedWindow = neighbour
        group.removeWindow(window)
    }

    /// A window of another width wraps its text anew; the first line on
    /// screen stays the same.
    private static func keepingText(of window: NSWindow, during change: () -> Void) {
        guard let editor = (window.windowController?.document as? TextDocument)?.editor else { return change() }
        editor.keepFirstVisibleLine {
            change()
            window.layoutIfNeeded()
        }
    }

    private static func finish(_ window: NSWindow) {
        window.tabGroup?.selectedWindow = window
        window.makeKeyAndOrderFront(nil)
        NotificationCenter.default.post(name: .editorTabsChanged, object: nil)
        SessionController.shared.scheduleSave() // the order of the tabs is part of it
    }
}
