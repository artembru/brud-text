import AppKit
@testable import Brud_Text
import Testing
import WorkspaceKit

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

@MainActor
@Suite(.serialized)
struct OneCopyAndOneTabTests {
    @Test func sNeverHandOver() {
        SingleInstance.checkAtLaunch(environment: ["XCTestConfigurationFilePath": "/tmp/x"])
        #expect(!SingleInstance.isHandingOver)
    }

    @Test func openingAFileThatIsOpenShowsTheSameDocument() async throws {
        let url = FileManager.default.temporaryDirectory.appending(path: "brud-once-\(UUID().uuidString).md")
        try Data("once\n".utf8).write(to: url)
        defer { try? FileManager.default.removeItem(at: url) }
        let controller = try #require(NSDocumentController.shared as? DocumentController)
        let first = try await controller.openDocument(withContentsOf: url, display: false).0
        let again = try await controller.openDocument(
            withContentsOf: URL(fileURLWithPath: url.path + "/../" + url.lastPathComponent).standardizedFileURL,
            display: false
        ).0
        #expect(first === again)
        #expect(controller.documents.filter { $0.fileURL?.lastPathComponent == url.lastPathComponent }.count == 1)
        first.close()
    }
}

@MainActor
struct UpdateCheckMenuTests {
    @Test func checkForUpdatesIsInTheAppMenu() throws {
        let appMenu = try #require(MainMenu.make().items.first?.submenu)
        #expect(appMenu.items.contains { $0.action == #selector(AppDelegate.checkForUpdates(_:)) })
    }

    @Test func runsNeverCheckTheNetwork() {
        // Returns at once under a test run; nothing is requested.
        UpdateController.checkAtLaunch(environment: ["XCTestConfigurationFilePath": "/tmp/x"])
    }
}
