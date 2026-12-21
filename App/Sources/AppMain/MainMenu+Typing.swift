import AppKit

/// Edit ▸ Substitutions and Spelling and Grammar, and View ▸ Zoom.
extension MainMenu {
    static func substitutionsItem() -> NSMenuItem {
        let menu = NSMenu(title: String(localized: "Substitutions"))
        for toggle in [SettingToggle.smartQuotes, .smartDashes, .textReplacement, .closesBrackets] {
            menu.addItem(toggle.menuItem())
        }
        return submenuItem(menu)
    }

    static func spellingItem() -> NSMenuItem {
        let menu = NSMenu(title: String(localized: "Spelling and Grammar"))
        menu.addItem(item(
            String(localized: "Show Spelling and Grammar"),
            #selector(NSText.showGuessPanel(_:)),
            ":"
        ))
        menu.addItem(item(String(localized: "Check Document Now"), #selector(NSText.checkSpelling(_:)), ";"))
        menu.addItem(.separator())
        menu.addItem(SettingToggle.checksSpelling.menuItem())
        menu.addItem(SettingToggle.checksGrammar.menuItem())
        return submenuItem(menu)
    }

    /// ⌘+ is also reachable as ⌘= without Shift, through a hidden twin.
    static func zoomItems() -> [NSMenuItem] {
        let zoomIn = item(String(localized: "Zoom In"), #selector(AppDelegate.zoomIn(_:)), "+")
        let zoomInTwin = item(String(localized: "Zoom In"), #selector(AppDelegate.zoomIn(_:)), "=")
        zoomInTwin.isHidden = true
        zoomInTwin.allowsKeyEquivalentWhenHidden = true
        return [
            zoomIn,
            zoomInTwin,
            item(String(localized: "Zoom Out"), #selector(AppDelegate.zoomOut(_:)), "-"),
            item(String(localized: "Actual Size"), #selector(AppDelegate.actualSize(_:)), "0"),
        ]
    }

    private static func submenuItem(_ menu: NSMenu) -> NSMenuItem {
        let item = NSMenuItem(title: menu.title, action: nil, keyEquivalent: "")
        item.submenu = menu
        return item
    }
}
