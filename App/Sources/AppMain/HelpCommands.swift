import AppKit

/// The Help menu: keyboard shortcuts, the README and reporting an issue.
@MainActor
enum HelpCommands {
    static let repository = URL(string: "https://github.com/artembru/brud-text")
    static let issues = URL(string: "https://github.com/artembru/brud-text/issues/new")

    static func menu() -> NSMenu {
        let menu = NSMenu(title: String(localized: "Help"))
        menu.addItem(MainMenu.item(
            String(localized: "Keyboard Shortcuts"),
            #selector(AppDelegate.showKeyboardShortcuts(_:)),
            "/",
            [.command, .shift]
        ))
        menu.addItem(.separator())
        menu.addItem(MainMenu.item(String(localized: "Brud Text on GitHub"), #selector(AppDelegate.openRepository(_:))))
        menu.addItem(MainMenu.item(String(localized: "Report an Issue…"), #selector(AppDelegate.reportIssue(_:))))
        menu.addItem(.separator())
        menu.addItem(MainMenu.item(
            String(localized: "Acknowledgements"),
            #selector(AppDelegate.showAcknowledgements(_:))
        ))
        return menu
    }

    /// Every command with a shortcut, read from the menus themselves so the
    /// list can't drift from what the keys do.
    static func shortcutsText(from mainMenu: NSMenu?) -> String {
        var lines = [String(localized: "Keyboard shortcuts"), ""]
        for top in mainMenu?.items ?? [] {
            guard let submenu = top.submenu else { continue }
            let entries = shortcuts(in: submenu, path: [])
            guard !entries.isEmpty else { continue }
            lines.append(submenu.title)
            lines += entries
            lines.append("")
        }
        return lines.joined(separator: "\n")
    }

    private static func shortcuts(in menu: NSMenu, path: [String]) -> [String] {
        menu.items.flatMap { item -> [String] in
            if let submenu = item.submenu { return shortcuts(in: submenu, path: path + [item.title]) }
            guard !item.isHidden,
                  MainMenu.declaredShortcut(of: item) != nil || !item.keyEquivalent.isEmpty else { return [] }
            let name = (path + [item.title]).joined(separator: " ▸ ")
            return ["  " + keys(of: item).padding(toLength: 10, withPad: " ", startingAt: 0) + name]
        }
    }

    /// The shortcut as Brud Text defines it, such as ⇧⌘P. macOS may adapt
    /// some keys to the keyboard layout; the list shows the defined ones.
    static func keys(of item: NSMenuItem) -> String {
        let declared = MainMenu.declaredShortcut(of: item)
        let modifiers = declared?.modifiers ?? item.keyEquivalentModifierMask
        let keyEquivalent = declared?.key ?? item.keyEquivalent
        var text = ""
        if modifiers.contains(.control) { text += "⌃" }
        if modifiers.contains(.option) { text += "⌥" }
        if modifiers.contains(.shift) { text += "⇧" }
        if modifiers.contains(.command) { text += "⌘" }
        let key: String = switch keyEquivalent {
        case String(UnicodeScalar(NSUpArrowFunctionKey).map(Character.init) ?? " "): "↑"
        case String(UnicodeScalar(NSDownArrowFunctionKey).map(Character.init) ?? " "): "↓"
        case "\u{1b}": "⎋"
        default: keyEquivalent.uppercased()
        }
        return text + key
    }
}
