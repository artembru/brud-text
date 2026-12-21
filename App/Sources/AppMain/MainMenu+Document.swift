import AppKit
import EditorKit
import WorkspaceKit

/// View ▸ Language and File ▸ Line Endings and encodings. Each item's tag
/// is the index of its choice in `TextDocument`'s lists.
extension MainMenu {
    static func languageItem() -> NSMenuItem {
        let menu = NSMenu(title: String(localized: "Language"))
        let automatic = item(
            String(localized: "Automatic (from the File Name)"),
            #selector(TextDocument.chooseLanguage(_:))
        )
        automatic.tag = -1
        menu.addItem(automatic)
        menu.addItem(.separator())
        for (index, language) in TextDocument.languages.enumerated() {
            let choice = item(language.displayName, #selector(TextDocument.chooseLanguage(_:)))
            choice.tag = index
            menu.addItem(choice)
        }
        return submenu(menu)
    }

    static func formatItems() -> [NSMenuItem] {
        let endings = NSMenu(title: String(localized: "Line Endings"))
        for (index, ending) in TextDocument.lineEndings.enumerated() {
            let choice = item(ending.menuTitle, #selector(TextDocument.convertLineEndings(_:)))
            choice.tag = index
            endings.addItem(choice)
        }
        return [
            submenu(endings),
            submenu(encodingMenu(
                String(localized: "Save with Encoding"),
                #selector(TextDocument.saveWithEncoding(_:))
            )),
            submenu(encodingMenu(
                String(localized: "Reopen with Encoding"),
                #selector(TextDocument.reopenWithEncoding(_:))
            )),
        ]
    }

    private static func encodingMenu(_ title: String, _ action: Selector) -> NSMenu {
        let menu = NSMenu(title: title)
        for (index, encoding) in TextDocument.encodings.enumerated() {
            let choice = item(encoding.displayName, action)
            choice.tag = index
            menu.addItem(choice)
        }
        return menu
    }

    private static func submenu(_ menu: NSMenu) -> NSMenuItem {
        let item = NSMenuItem(title: menu.title, action: nil, keyEquivalent: "")
        item.submenu = menu
        return item
    }
}

private extension LineEnding {
    var menuTitle: String {
        switch self {
        case .lf: String(localized: "macOS and Linux (LF)")
        case .crlf: String(localized: "Windows (CRLF)")
        case .cr: String(localized: "Classic Mac (CR)")
        }
    }
}
