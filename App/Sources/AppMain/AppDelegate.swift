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
        _ = restoreSessionOnce()
    }

    func applicationShouldOpenUntitledFile(_: NSApplication) -> Bool {
        !restoreSessionOnce()
    }

    func applicationShouldTerminate(_: NSApplication) -> NSApplication.TerminateReply {
        SessionController.shared.prepareToTerminate()
        return .terminateNow
    }

    func applicationSupportsSecureRestorableState(_: NSApplication) -> Bool {
        true
    }
}
