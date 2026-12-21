import AppKit
import EditorKit

/// Format (Markdown) and Edit ▸ Lines.
extension MainMenu {
    private static let arrow = { (key: Int) in String(UnicodeScalar(key).map(Character.init) ?? " ") }

    static func formatMenu() -> NSMenu {
        let menu = NSMenu(title: String(localized: "Format"))
        menu.addItem(item(String(localized: "Bold"), EditorCommand.toggleBold, "b"))
        menu.addItem(item(String(localized: "Italic"), EditorCommand.toggleItalic, "i"))
        menu.addItem(item(String(localized: "Inline Code"), EditorCommand.toggleInlineCode, "c", [.command, .option]))
        menu.addItem(item(String(localized: "Link"), EditorCommand.insertLink, "k"))
        menu.addItem(item(String(localized: "Toggle Checkbox"), EditorCommand.toggleTaskItem, "t", [.command, .option]))
        menu.addItem(.separator())
        let headings = NSMenu(title: String(localized: "Heading"))
        for level in 1 ... 6 {
            let heading = item(
                String(localized: "Heading \(level)"),
                EditorCommand.setHeadingLevel,
                "\(level)",
                [.command, .option]
            )
            heading.tag = level
            headings.addItem(heading)
        }
        let body = item(String(localized: "Body Text"), EditorCommand.setHeadingLevel, "0", [.command, .option])
        body.tag = 0
        headings.addItem(body)
        let headingItem = NSMenuItem(title: headings.title, action: nil, keyEquivalent: "")
        headingItem.submenu = headings
        menu.addItem(headingItem)
        return menu
    }

    static func linesItem() -> NSMenuItem {
        let menu = NSMenu(title: String(localized: "Lines"))
        menu.addItem(item(String(localized: "Toggle Comment"), EditorCommand.toggleComment, "/"))
        menu.addItem(item(String(localized: "Duplicate Line"), EditorCommand.duplicateLine, "d", [.command, .shift]))
        menu.addItem(item(
            String(localized: "Move Line Up"),
            EditorCommand.moveLineUp,
            arrow(NSUpArrowFunctionKey),
            [.command, .option]
        ))
        menu.addItem(item(
            String(localized: "Move Line Down"),
            EditorCommand.moveLineDown,
            arrow(NSDownArrowFunctionKey),
            [.command, .option]
        ))
        menu.addItem(.separator())
        menu.addItem(item(String(localized: "Go to Line…"), #selector(TextDocument.goToLine(_:)), "l"))
        let lines = NSMenuItem(title: menu.title, action: nil, keyEquivalent: "")
        lines.submenu = menu
        return lines
    }
}
