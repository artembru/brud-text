import AppKit

@main
@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    static func main() {
        // The first document controller created becomes the shared one.
        _ = DocumentController()
        let app = NSApplication.shared
        let delegate = AppDelegate()
        app.delegate = delegate
        app.mainMenu = MainMenu.make()
        withExtendedLifetime(delegate) {
            app.run()
        }
    }

    /// nil until the session has been restored; then whether it had tabs.
    private var restoredSession: Bool?

    /// AppKit may ask about an untitled window before or after launch has
    /// finished, so the session is restored by whichever comes first.
    private func restoreSessionOnce() -> Bool {
        if let restoredSession { return restoredSession }
        let restored = SessionController.shared.restore()
        restoredSession = restored
        return restored
    }

    func applicationDidFinishLaunching(_: Notification) {
        SettingsController.shared.apply()
        _ = restoreSessionOnce()
    }

    func applicationShouldOpenUntitledFile(_: NSApplication) -> Bool {
        !restoreSessionOnce()
    }

    /// View ▸ Show Minimap changes the setting, so it holds for every document.
    @objc func toggleMinimap(_: Any?) {
        SettingsController.shared.settings.showsMinimap.toggle()
    }

    @objc func showSettings(_: Any?) {
        SettingsController.shared.showWindow()
    }

    @objc func openFolder(_: Any?) {
        WorkspaceController.shared.chooseFolder()
    }

    @objc func quickOpen(_: Any?) {
        WorkspaceController.shared.showQuickOpen()
    }

    @objc func makeDefaultForMarkdown(_: Any?) {
        DefaultAppCommand.makeDefaultForMarkdown()
    }

    func applicationShouldTerminate(_: NSApplication) -> NSApplication.TerminateReply {
        SessionController.shared.prepareToTerminate()
        return .terminateNow
    }

    func applicationSupportsSecureRestorableState(_: NSApplication) -> Bool {
        true
    }
}

extension AppDelegate: NSMenuItemValidation {
    /// Shows a check mark once Brud Text already opens Markdown files.
    func validateMenuItem(_ menuItem: NSMenuItem) -> Bool {
        switch menuItem.action {
        case #selector(makeDefaultForMarkdown(_:)):
            menuItem.state = DefaultAppCommand.isDefaultForMarkdown ? .on : .off
            return true
        case #selector(toggleMinimap(_:)):
            menuItem.state = SettingsController.shared.settings.showsMinimap ? .on : .off
            return true
        case #selector(quickOpen(_:)):
            return WorkspaceController.shared.index != nil
        default:
            return true
        }
    }
}
