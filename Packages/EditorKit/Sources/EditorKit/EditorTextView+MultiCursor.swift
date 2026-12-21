import AppKit

/// Multiple-cursor commands (see `MultiCursor`), reached through
/// `EditorCommand` from the Edit menu.
extension EditorTextView {
    @objc func addCursorAbove(_: Any?) {
        multiCursor.addCursor(up: true)
    }

    @objc func addCursorBelow(_: Any?) {
        multiCursor.addCursor(up: false)
    }

    @objc func addNextOccurrence(_: Any?) {
        multiCursor.addNextOccurrence()
    }

    @objc func selectAllOccurrences(_: Any?) {
        multiCursor.selectAllOccurrences()
    }

    @objc func splitSelectionIntoLines(_: Any?) {
        multiCursor.splitSelectionIntoLines()
    }
}
