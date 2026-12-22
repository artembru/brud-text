import AppKit
@testable import Brud_Text
import Testing

@MainActor
struct HelpAndShortcutTests {
    @Test func noTwoCommandsShareAShortcut() {
        _ = MainMenu.make()
        var seen: [String: String] = [:]
        // The Zoom In twin (⌘=) is the same command as ⌘+.
        for shortcut in MainMenu.declaredShortcuts {
            let keys = "\(shortcut.modifiers.rawValue)-\(shortcut.key.lowercased())"
            #expect(
                seen[keys] == nil || seen[keys] == shortcut.title,
                "\(shortcut.title) and \(seen[keys] ?? "") share a shortcut"
            )
            seen[keys] = shortcut.title
        }
        #expect(seen.count > 40)
    }

    @Test func theShortcutListComesFromTheMenus() {
        let text = HelpCommands.shortcutsText(from: MainMenu.make())
        #expect(text.contains("⌘B        Bold"))
        #expect(text.contains("⌘Z        Undo"))
        #expect(text.contains("⌘W        Close"))
        #expect(text.contains("⇧⌘P       Print…"))
        #expect(text.contains("⌥⌘1       Heading ▸ Heading 1"))
    }

    @Test func helpMenuHasItsCommands() throws {
        let help = try #require(MainMenu.make().items.last?.submenu)
        let actions = help.items.compactMap(\.action)
        #expect(actions.contains(#selector(AppDelegate.showKeyboardShortcuts(_:))))
        #expect(actions.contains(#selector(AppDelegate.reportIssue(_:))))
        #expect(actions.contains(#selector(AppDelegate.showAcknowledgements(_:))))
    }
}
