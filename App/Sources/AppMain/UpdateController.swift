import AppKit
import WorkspaceKit

/// The light update check: one request to GitHub at launch (the app's only
/// network call), and an "Update available" alert when a newer release is
/// out. Update Now runs the same installer as the README's install line,
/// which quits this app, replaces it and opens the new version.
@MainActor
enum UpdateController {
    /// Set while an offer waits for Brud Text to come to the front.
    private static var waitingForActivation: NSObjectProtocol?

    private static var runningVersion: String {
        Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "0"
    }

    /// At launch, if the person hasn't turned the check off.
    static func checkAtLaunch(environment: [String: String] = ProcessInfo.processInfo.environment) {
        // Unit test runs launch the app too; they never reach the network. A
        // development build would offer to replace the released app.
        guard environment["XCTestConfigurationFilePath"] == nil,
              !AppIdentity.isDevelopment,
              SettingsController.shared.settings.checksForUpdates
        else { return }
        check(userAsked: false)
    }

    /// Brud Text ▸ Check for Updates… also says when there is nothing new.
    static func check(userAsked: Bool) {
        guard let url = UpdateCheck.latestReleaseURL else { return }
        var request = URLRequest(url: url, timeoutInterval: UpdateTiming.timeout)
        request.setValue("application/vnd.github+json", forHTTPHeaderField: "Accept")
        Task {
            let data: Data
            do {
                (data, _) = try await URLSession.shared.data(for: request)
            } catch {
                if userAsked { showProblem() }
                return
            }
            let release = UpdateCheck.newerRelease(in: data, than: runningVersion)
            if let release, userAsked || release.version != SettingsController.shared.settings.skippedUpdateVersion {
                offer(release)
            } else if userAsked {
                showUpToDate()
            }
        }
    }

    /// Asks only while Brud Text is in front: an alert raised behind other
    /// apps would block the app unseen (it can launch in the background).
    private static func offer(_ release: UpdateCheck.Release) {
        guard NSApp.isActive else {
            guard waitingForActivation == nil else { return }
            waitingForActivation = NotificationCenter.default.addObserver(
                forName: NSApplication.didBecomeActiveNotification, object: nil, queue: .main
            ) { _ in
                MainActor.assumeIsolated {
                    if let waitingForActivation { NotificationCenter.default.removeObserver(waitingForActivation) }
                    waitingForActivation = nil
                    offer(release)
                }
            }
            return
        }
        let alert = NSAlert()
        alert.messageText = String(localized: "Update available")
        let current = runningVersion
        alert.informativeText = String(
            localized: "Brud Text \(release.version) is out; you have \(current). Brud Text reopens with your tabs."
        )
        alert.addButton(withTitle: String(localized: "Update Now"))
        alert.addButton(withTitle: String(localized: "Later"))
        alert.addButton(withTitle: String(localized: "Skip This Version"))
        alert.addButton(withTitle: String(localized: "What’s New"))
        switch alert.runModal() {
        case .alertFirstButtonReturn: install()
        case .alertThirdButtonReturn: SettingsController.shared.settings.skippedUpdateVersion = release.version
        case NSApplication.ModalResponse(rawValue: NSApplication.ModalResponse.alertThirdButtonReturn.rawValue + 1):
            NSWorkspace.shared.open(release.pageURL)
        default: break
        }
    }

    /// Runs the installer, detached, so it outlives this app when it quits it.
    private static func install() {
        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/bin/bash")
        process.arguments = ["-c", "nohup bash -c '\(UpdateCheck.installCommand)' >/dev/null 2>&1 &"]
        do {
            try process.run()
        } catch {
            showProblem()
        }
    }

    private static func showUpToDate() {
        let alert = NSAlert()
        alert.messageText = String(localized: "Brud Text is up to date")
        alert.informativeText = String(localized: "You have the latest version, \(runningVersion).")
        alert.runModal()
    }

    private static func showProblem() {
        let alert = NSAlert()
        alert.messageText = String(localized: "Brud Text couldn’t check for updates")
        alert.informativeText = String(localized: "Check your internet connection and try again.")
        alert.runModal()
    }
}

private enum UpdateTiming {
    static let timeout: TimeInterval = 10
}
