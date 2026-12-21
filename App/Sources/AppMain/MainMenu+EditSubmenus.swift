import AppKit
import EditorKit

/// The Edit menu's submenus: multiple cursors and find.
extension MainMenu {
    private struct FindEntry {
        let title: String
        let key: String
        let action: NSTextFinder.Action
        var modifiers: NSEvent.ModifierFlags = [.command]
    }

    /// Option-click also adds a cursor; Escape returns to one.
    static func multipleCursorsMenu() -> NSMenu {
        let menu = NSMenu(title: String(localized: "Multiple Cursors"))
        let arrow = { (key: Int) in String(UnicodeScalar(key).map(Character.init) ?? " ") }
        menu.addItem(item(String(localized: "Add Next Occurrence"), EditorCommand.addNextOccurrence, "d"))
        menu.addItem(item(
            String(localized: "Select All Occurrences"),
            EditorCommand.selectAllOccurrences,
            "g",
            [.command, .control]
        ))
        menu.addItem(item(
            String(localized: "Add Cursor Above"),
            EditorCommand.addCursorAbove,
            arrow(NSUpArrowFunctionKey),
            [.control, .shift]
        ))
        menu.addItem(item(
            String(localized: "Add Cursor Below"),
            EditorCommand.addCursorBelow,
            arrow(NSDownArrowFunctionKey),
            [.control, .shift]
        ))
        menu.addItem(item(
            String(localized: "Split Selection into Lines"),
            EditorCommand.splitSelectionIntoLines,
            "l",
            [.command, .shift]
        ))
        return menu
    }

    static func findMenu() -> NSMenu {
        let menu = NSMenu(title: String(localized: "Find"))
        let entries = [
            FindEntry(title: String(localized: "Find…"), key: "f", action: .showFindInterface),
            FindEntry(
                title: String(localized: "Find and Replace…"),
                key: "f",
                action: .showReplaceInterface,
                modifiers: [.command, .option]
            ),
            FindEntry(title: String(localized: "Find Next"), key: "g", action: .nextMatch),
            FindEntry(
                title: String(localized: "Find Previous"),
                key: "g",
                action: .previousMatch,
                modifiers: [.command, .shift]
            ),
            FindEntry(title: String(localized: "Use Selection for Find"), key: "e", action: .setSearchString),
        ]
        for entry in entries {
            let menuItem = item(
                entry.title,
                #selector(NSResponder.performTextFinderAction(_:)),
                entry.key,
                entry.modifiers
            )
            menuItem.tag = entry.action.rawValue
            menu.addItem(menuItem)
        }
        return menu
    }
}
