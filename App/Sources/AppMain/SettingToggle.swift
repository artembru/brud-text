import AppKit
import WorkspaceKit

/// The on-off settings that have a menu command. A menu item's tag is the
/// toggle's raw value; the commands change the setting, so it holds for
/// every document and the Settings window shows the same state.
@MainActor
enum SettingToggle: Int, CaseIterable {
    case smartQuotes
    case smartDashes
    case textReplacement
    case checksSpelling
    case checksGrammar
    case closesBrackets
    case minimap
    case statusBar
    case invisibles
    case savesAutomatically
    case syntaxColors

    var keyPath: WritableKeyPath<AppSettings, Bool> {
        switch self {
        case .smartQuotes: \.smartQuotes
        case .smartDashes: \.smartDashes
        case .textReplacement: \.textReplacement
        case .checksSpelling: \.checksSpelling
        case .checksGrammar: \.checksGrammar
        case .closesBrackets: \.closesBrackets
        case .minimap: \.showsMinimap
        case .statusBar: \.showsStatusBar
        case .invisibles: \.showsInvisibles
        case .savesAutomatically: \.savesAutomatically
        case .syntaxColors: \.usesSyntaxColors
        }
    }

    var title: String {
        switch self {
        case .smartQuotes: String(localized: "Smart Quotes")
        case .smartDashes: String(localized: "Smart Dashes")
        case .textReplacement: String(localized: "Text Replacement")
        case .checksSpelling: String(localized: "Check Spelling While Typing")
        case .checksGrammar: String(localized: "Check Grammar With Spelling")
        case .closesBrackets: String(localized: "Close Brackets and Quotes")
        case .minimap: String(localized: "Show Minimap")
        case .statusBar: String(localized: "Show Status Bar")
        case .invisibles: String(localized: "Show Invisible Characters")
        case .savesAutomatically: String(localized: "Save Automatically")
        case .syntaxColors: String(localized: "Syntax Colors")
        }
    }

    func menuItem(key: String = "", modifiers: NSEvent.ModifierFlags = [.command]) -> NSMenuItem {
        let item = MainMenu.item(title, #selector(AppDelegate.toggleSetting(_:)), key, modifiers)
        item.tag = rawValue
        return item
    }
}
