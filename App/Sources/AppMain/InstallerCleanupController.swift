import AppKit
import WorkspaceKit

/// After an install from the disk image, offers once to move that image to the
/// Trash. A disk image can't run code, so the installed app does the asking.
@MainActor
enum InstallerCleanupController {
    private static var runningBuild: String {
        let info = Bundle.main.infoDictionary
        return "\(info?["CFBundleShortVersionString"] ?? "?") (\(info?["CFBundleVersion"] ?? "?"))"
    }

    /// Looks in the background, once the window is up, so launch never waits.
    static func offerAtLaunch(environment: [String: String] = ProcessInfo.processInfo.environment) {
        let build = runningBuild
        guard mayAsk(environment: environment, isDevelopment: AppIdentity.isDevelopment, build: build) else { return }
        if UserDefaults.standard.bool(forKey: InstallerCleanup.installScriptArgument) {
            SettingsController.shared.settings.installerCleanupAskedBuild = build
            return
        }
        let cleanup = InstallerCleanup(app: Bundle.main.bundleURL)
        Task {
            try? await Task.sleep(for: CleanupTiming.delay)
            let image: InstallerImage?
            do {
                image = try await Task.detached(priority: .utility) { try cleanup.findImage() }.value
            } catch {
                return NSLog("Brud Text: could not list the disk images: %@", "\(error)")
            }
            if let image, let window = freeWindow {
                // Before the answer, so quitting instead of answering counts too.
                SettingsController.shared.settings.installerCleanupAskedBuild = build
                ask(about: image, cleanup: cleanup, in: window)
            }
        }
    }

    /// Never in test runs or development builds, and once per installed build.
    static func mayAsk(
        environment: [String: String],
        isDevelopment: Bool,
        build: String,
        settings: AppSettings = SettingsController.shared.settings
    ) -> Bool {
        environment["XCTestConfigurationFilePath"] == nil && !isDevelopment
            && settings.installerCleanupAskedBuild != build
    }

    /// A document window with nothing else to answer; without one, the
    /// question waits for the next launch.
    private static var freeWindow: NSWindow? {
        guard NSApp.modalWindow == nil else { return nil }
        let windows = [NSApp.mainWindow].compactMap(\.self) + NSApp.orderedWindows
        return windows.first { $0.isVisible && $0.windowController?.document != nil && $0.attachedSheet == nil }
    }

    private static func ask(about image: InstallerImage, cleanup: InstallerCleanup, in window: NSWindow) {
        let alert = NSAlert()
        alert.messageText = String(localized: "Move the installer to the Trash?")
        alert.informativeText = String(localized: "Brud Text is installed. The disk image isn’t needed any more.")
        let move = alert.addButton(withTitle: String(localized: "Move to Trash"))
        let keep = alert.addButton(withTitle: String(localized: "Keep"))
        // The question can appear mid-sentence: a typed Return must not answer it.
        move.keyEquivalent = ""
        keep.keyEquivalent = "\u{1b}"
        alert.beginSheetModal(for: window) { response in
            guard response == .alertFirstButtonReturn else { return }
            Task {
                do {
                    try await Task.detached { try await cleanup.moveToTrash(image) }.value
                } catch {
                    show(error as? InstallerCleanupError ?? .notMoved, in: window)
                }
            }
        }
    }

    private static func show(_ problem: InstallerCleanupError, in window: NSWindow) {
        let alert = NSAlert()
        alert.messageText = switch problem {
        case .changed:
            String(localized: "The installer was ejected or changed, so it was left where it is.")
        case .notEjected:
            String(localized: "The disk image is still in use, so the installer was left where it is.")
        case .notMoved:
            String(localized: "The installer couldn’t be moved to the Trash, so it was left where it is.")
        }
        alert.beginSheetModal(for: window)
    }
}

private enum CleanupTiming {
    /// Lets the window appear and take the first keystrokes before looking.
    static let delay: Duration = .seconds(1)
}
