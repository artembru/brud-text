import AppKit
import EditorKit

/// Builds the main menu in code. Standard actions go to the first responder,
/// so AppKit routes them to the app, document or text view.
@MainActor
enum MainMenu {
    static func make() -> NSMenu {
        declaredShortcuts = []
        declaredByItem = [:]
        let menu = NSMenu()
        for submenu in [appMenu(), fileMenu(), editMenu(), formatMenu(), viewMenu(), windowMenu(), helpMenu()] {
            let item = NSMenuItem()
            item.submenu = submenu
            menu.addItem(item)
        }
        return menu
    }

    static func appMenu(isDevelopment: Bool = AppIdentity.isDevelopment) -> NSMenu {
        let appName = AppIdentity.name
        let menu = NSMenu(title: appName)
        menu.addItem(item(
            String(localized: "About \(appName)"),
            #selector(NSApplication.orderFrontStandardAboutPanel(_:))
        ))
        if !isDevelopment {
            menu.addItem(item(String(localized: "Check for Updates…"), #selector(AppDelegate.checkForUpdates(_:))))
        }
        menu.addItem(.separator())
        menu.addItem(item(String(localized: "Settings…"), #selector(AppDelegate.showSettings(_:)), ","))
        if !isDevelopment {
            menu.addItem(item(
                String(localized: "Make Default for Text and Code Files…"),
                #selector(AppDelegate.makeDefaultForTextAndCode(_:))
            ))
        }
        menu.addItem(.separator())
        let services = NSMenuItem(title: String(localized: "Services"), action: nil, keyEquivalent: "")
        services.submenu = NSMenu()
        NSApp.servicesMenu = services.submenu
        menu.addItem(services)
        menu.addItem(.separator())
        menu.addItem(item(String(localized: "Hide \(appName)"), #selector(NSApplication.hide(_:)), "h"))
        menu.addItem(item(
            String(localized: "Hide Others"),
            #selector(NSApplication.hideOtherApplications(_:)),
            "h",
            [.command, .option]
        ))
        menu.addItem(item(String(localized: "Show All"), #selector(NSApplication.unhideAllApplications(_:))))
        menu.addItem(.separator())
        menu.addItem(item(String(localized: "Quit \(appName)"), #selector(NSApplication.terminate(_:)), "q"))
        return menu
    }

    private static func fileMenu() -> NSMenu {
        let menu = NSMenu(title: String(localized: "File"))
        menu.addItem(item(String(localized: "New"), #selector(NSDocumentController.newDocument(_:)), "n"))
        menu.addItem(item(String(localized: "New Tab"), #selector(NSResponder.newWindowForTab(_:)), "t"))
        menu.addItem(item(String(localized: "Open…"), #selector(NSDocumentController.openDocument(_:)), "o"))
        menu.addItem(item(
            String(localized: "Open Folder…"),
            #selector(AppDelegate.openFolder(_:)),
            "o",
            [.command, .shift]
        ))
        menu.addItem(item(String(localized: "Quick Open…"), #selector(AppDelegate.quickOpen(_:)), "p"))
        let folderActions = NSMenuItem(title: String(localized: "Folder"), action: nil, keyEquivalent: "")
        folderActions.submenu = SidebarViewController.fileActionsMenu()
        menu.addItem(folderActions)
        menu.addItem(openRecentItem())
        menu.addItem(.separator())
        menu.addItem(item(String(localized: "Close"), #selector(NSWindow.performClose(_:)), "w"))
        menu.addItem(item(String(localized: "Save"), #selector(NSDocument.save(_:)), "s"))
        menu.addItem(item(
            String(localized: "Save As…"),
            #selector(NSDocument.saveAs(_:)),
            "s",
            [.command, .shift]
        ))
        menu.addItem(exportItem())
        menu.addItem(.separator())
        for format in formatItems() {
            menu.addItem(format)
        }
        menu.addItem(item(String(localized: "Revert to Saved"), #selector(NSDocument.revertToSaved(_:))))
        menu.addItem(SettingToggle.savesAutomatically.menuItem())
        menu.addItem(.separator())
        menu.addItem(item(
            String(localized: "Print…"),
            #selector(NSDocument.printDocument(_:)),
            "p",
            [.command, .shift]
        ))
        return menu
    }

    /// Each item's tag is its format's index in `ExportFormat.allCases`.
    private static func exportItem() -> NSMenuItem {
        let submenu = NSMenu(title: String(localized: "Export As"))
        for (index, format) in ExportFormat.allCases.enumerated() {
            let formatItem = item(format.title, #selector(TextDocument.exportDocument(_:)))
            formatItem.tag = index
            submenu.addItem(formatItem)
        }
        let export = NSMenuItem(title: String(localized: "Export As"), action: nil, keyEquivalent: "")
        export.submenu = submenu
        return export
    }

    /// NSDocumentController fills the submenu that holds the Clear Menu item
    /// (action `clearRecentDocuments:`) with recent files; no nib is needed.
    private static func openRecentItem() -> NSMenuItem {
        let submenu = NSMenu(title: String(localized: "Open Recent"))
        submenu.addItem(item(
            String(localized: "Clear Menu"),
            #selector(NSDocumentController.clearRecentDocuments(_:)),
            "",
            []
        ))
        let openRecent = NSMenuItem(title: String(localized: "Open Recent"), action: nil, keyEquivalent: "")
        openRecent.submenu = submenu
        return openRecent
    }

    private static func editMenu() -> NSMenu {
        let menu = NSMenu(title: String(localized: "Edit"))
        menu.addItem(item(String(localized: "Undo"), Selector(("undo:")), "z"))
        menu.addItem(item(String(localized: "Redo"), Selector(("redo:")), "z", [.command, .shift]))
        menu.addItem(.separator())
        menu.addItem(item(String(localized: "Cut"), #selector(NSText.cut(_:)), "x"))
        menu.addItem(item(String(localized: "Copy"), #selector(NSText.copy(_:)), "c"))
        menu.addItem(item(String(localized: "Paste"), #selector(NSText.paste(_:)), "v"))
        menu.addItem(item(String(localized: "Delete"), #selector(NSText.delete(_:)), "", []))
        menu.addItem(item(String(localized: "Select All"), #selector(NSText.selectAll(_:)), "a"))
        menu.addItem(.separator())
        menu.addItem(item(String(localized: "Shift Right"), EditorCommand.shiftRight, "]"))
        menu.addItem(item(String(localized: "Shift Left"), EditorCommand.shiftLeft, "["))
        menu.addItem(item(
            String(localized: "Move Block Up"),
            EditorCommand.moveBlockUp,
            String(UnicodeScalar(NSUpArrowFunctionKey).map(Character.init) ?? " "),
            [.command, .control]
        ))
        menu.addItem(item(
            String(localized: "Move Block Down"),
            EditorCommand.moveBlockDown,
            String(UnicodeScalar(NSDownArrowFunctionKey).map(Character.init) ?? " "),
            [.command, .control]
        ))
        menu.addItem(.separator())
        let cursors = NSMenuItem(title: String(localized: "Multiple Cursors"), action: nil, keyEquivalent: "")
        cursors.submenu = multipleCursorsMenu()
        menu.addItem(cursors)
        let find = NSMenuItem(title: String(localized: "Find"), action: nil, keyEquivalent: "")
        find.submenu = findMenu()
        menu.addItem(find)
        menu.addItem(linesItem())
        menu.addItem(substitutionsItem())
        menu.addItem(spellingItem())
        return menu
    }

    private static func viewMenu() -> NSMenu {
        let menu = NSMenu(title: String(localized: "View"))
        menu.addItem(item(String(localized: "Live Preview"), EditorCommand.toggleRichMode, "m", [.command, .shift]))
        menu.addItem(languageItem())
        menu.addItem(.separator())
        menu.addItem(item(
            String(localized: "Show Sidebar"),
            #selector(NSSplitViewController.toggleSidebar(_:)),
            "s",
            [.command, .control]
        ))
        menu.addItem(item(
            String(localized: "Show Line Numbers"),
            EditorCommand.toggleLineNumbers,
            "l",
            [.command, .option]
        ))
        menu.addItem(item(String(localized: "Wrap Lines"), EditorCommand.toggleSoftWrap, "w", [.command, .option]))
        menu.addItem(SettingToggle.minimap.menuItem(key: "m", modifiers: [.command, .option]))
        menu.addItem(SettingToggle.statusBar.menuItem())
        menu.addItem(SettingToggle.invisibles.menuItem(key: "i", modifiers: [.command, .shift]))
        menu.addItem(SettingToggle.syntaxColors.menuItem(key: "c", modifiers: [.command, .control]))
        menu.addItem(.separator())
        for zoom in zoomItems() {
            menu.addItem(zoom)
        }
        menu.addItem(.separator())
        menu.addItem(item(
            String(localized: "Show All Tabs"),
            #selector(NSWindow.toggleTabOverview(_:)),
            "\\",
            [.command, .shift]
        ))
        menu.addItem(.separator())
        menu.addItem(item(
            String(localized: "Enter Full Screen"),
            #selector(NSWindow.toggleFullScreen(_:)),
            "f",
            [.command, .control]
        ))
        return menu
    }

    private static func windowMenu() -> NSMenu {
        let menu = NSMenu(title: String(localized: "Window"))
        menu.addItem(item(String(localized: "Minimize"), #selector(NSWindow.performMiniaturize(_:)), "m"))
        menu.addItem(item(String(localized: "Zoom"), #selector(NSWindow.performZoom(_:))))
        menu.addItem(.separator())
        menu.addItem(item(
            String(localized: "Show Previous Tab"),
            #selector(NSWindow.selectPreviousTab(_:)),
            "\t",
            [.control, .shift]
        ))
        menu.addItem(item(String(localized: "Show Next Tab"), #selector(NSWindow.selectNextTab(_:)), "\t", [.control]))
        menu.addItem(item(String(localized: "Move Tab to New Window"), #selector(NSWindow.moveTabToNewWindow(_:))))
        menu.addItem(item(String(localized: "Merge All Windows"), #selector(NSWindow.mergeAllWindows(_:))))
        menu.addItem(.separator())
        menu.addItem(item(String(localized: "Bring All to Front"), #selector(NSApplication.arrangeInFront(_:))))
        NSApp.windowsMenu = menu
        return menu
    }

    /// An empty Help menu still gets the system menu search field.
    /// The Help menu also gets the system menu search field.
    private static func helpMenu() -> NSMenu {
        let menu = HelpCommands.menu()
        NSApp.helpMenu = menu
        return menu
    }

    static func item(
        _ title: String,
        _ action: Selector,
        _ key: String = "",
        _ modifiers: NSEvent.ModifierFlags = [.command]
    ) -> NSMenuItem {
        let item = NSMenuItem(title: title, action: action, keyEquivalent: key)
        item.keyEquivalentModifierMask = modifiers
        if !key.isEmpty {
            let shortcut = DeclaredShortcut(title: title, key: key, modifiers: modifiers)
            declaredShortcuts.append(shortcut)
            declaredByItem[ObjectIdentifier(item)] = shortcut
        }
        return item
    }

    /// Every shortcut as written here. macOS may remap keys for the keyboard
    /// layout in use, so tests check these for clashes, not the menu items.
    struct DeclaredShortcut {
        let title: String
        let key: String
        let modifiers: NSEvent.ModifierFlags
    }

    private(set) static var declaredShortcuts: [DeclaredShortcut] = []
    private static var declaredByItem: [ObjectIdentifier: DeclaredShortcut] = [:]

    /// The shortcut an item was given here, before any layout remapping.
    static func declaredShortcut(of item: NSMenuItem) -> DeclaredShortcut? {
        declaredByItem[ObjectIdentifier(item)]
    }
}
