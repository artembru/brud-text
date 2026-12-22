import AppKit
import WorkspaceKit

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

    func applicationWillFinishLaunching(_: Notification) {
        SingleInstance.checkAtLaunch()
    }

    func applicationDidFinishLaunching(_: Notification) {
        if SingleInstance.isHandingOver { return SingleInstance.finishHandOver() }
        SettingsController.shared.apply()
        _ = restoreSessionOnce()
        UpdateController.checkAtLaunch()
        InstallerCleanupController.offerAtLaunch()
    }

    func applicationShouldOpenUntitledFile(_: NSApplication) -> Bool {
        !SingleInstance.isHandingOver && !restoreSessionOnce()
    }

    /// Menu commands that flip a setting (see `SettingToggle`).
    @objc func toggleSetting(_ sender: NSMenuItem) {
        guard let toggle = SettingToggle(rawValue: sender.tag) else { return }
        SettingsController.shared.settings[keyPath: toggle.keyPath].toggle()
    }

    @objc func zoomIn(_: Any?) {
        SettingsController.shared.settings.zoom *= AppSettings.zoomStep
    }

    @objc func zoomOut(_: Any?) {
        SettingsController.shared.settings.zoom /= AppSettings.zoomStep
    }

    @objc func actualSize(_: Any?) {
        SettingsController.shared.settings.zoom = 1
    }

    @objc func showAcknowledgements(_: Any?) {
        guard let url = Bundle.main.url(forResource: "Acknowledgements", withExtension: "txt"),
              let text = try? String(contentsOf: url, encoding: .utf8)
        else { return NSLog("Brud Text: Acknowledgements.txt is missing from the app") }
        ReadOnlyTextWindow.show(title: String(localized: "Acknowledgements"), text: text)
    }

    @objc func checkForUpdates(_: Any?) {
        UpdateController.check(userAsked: true)
    }

    @objc func showKeyboardShortcuts(_: Any?) {
        ReadOnlyTextWindow.show(
            title: String(localized: "Keyboard Shortcuts"),
            text: HelpCommands.shortcutsText(from: NSApp.mainMenu)
        )
    }

    @objc func openRepository(_: Any?) {
        if let url = HelpCommands.repository { NSWorkspace.shared.open(url) }
    }

    @objc func reportIssue(_: Any?) {
        if let url = HelpCommands.issues { NSWorkspace.shared.open(url) }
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
        // If saving fails here, DocumentController's review has already asked
        // about every edited document.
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
        case #selector(toggleSetting(_:)):
            guard let toggle = SettingToggle(rawValue: menuItem.tag) else { return false }
            menuItem.state = SettingsController.shared.settings[keyPath: toggle.keyPath] ? .on : .off
            return true
        case #selector(zoomIn(_:)):
            return SettingsController.shared.settings.zoom < AppSettings.zoomLevels.upperBound
        case #selector(zoomOut(_:)):
            return SettingsController.shared.settings.zoom > AppSettings.zoomLevels.lowerBound
        case #selector(actualSize(_:)):
            return SettingsController.shared.settings.zoom != 1
        case #selector(quickOpen(_:)):
            return WorkspaceController.shared.index != nil
        default:
            return true
        }
    }
}
