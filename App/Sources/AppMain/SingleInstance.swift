import AppKit

/// One running copy at a time. Two copies (say, two builds of the app)
/// would share the session folder, and whichever saved last would drop the
/// other's tabs. A copy that starts while another runs hands its files over,
/// brings the other forward and quits without touching the session.
@MainActor
enum SingleInstance {
    /// The copy this one is handing over to, once launch found one.
    private(set) static var runningCopy: NSRunningApplication?

    static var isHandingOver: Bool { runningCopy != nil }

    /// Looks for another running copy; none under tests, whose host app
    /// must run beside the person's own copy.
    static func checkAtLaunch(environment: [String: String] = ProcessInfo.processInfo.environment) {
        guard environment["XCTestConfigurationFilePath"] == nil, let bundleID = Bundle.main.bundleIdentifier
        else { return }
        let current = ProcessInfo.processInfo.processIdentifier
        runningCopy = NSRunningApplication.runningApplications(withBundleIdentifier: bundleID)
            .first { $0.processIdentifier != current && !$0.isTerminated }
    }

    private static var pendingHandOvers = 0
    private static var launchFinished = false

    /// Opens `urls` in the running copy.
    static func handOver(_ urls: [URL]) {
        guard let runningCopy, let appURL = runningCopy.bundleURL, !urls.isEmpty else { return }
        pendingHandOvers += 1
        let configuration = NSWorkspace.OpenConfiguration()
        configuration.activates = true
        NSWorkspace.shared.open(urls, withApplicationAt: appURL, configuration: configuration) { _, error in
            if let error { NSLog("Brud Text: could not hand files to the running copy: %@", "\(error)") }
            Task { @MainActor in
                pendingHandOvers -= 1
                quitWhenDone()
            }
        }
    }

    /// Brings the running copy forward and quits this one, once files that
    /// arrive with the launch have been handed over.
    static func finishHandOver() {
        runningCopy?.activate()
        DispatchQueue.main.asyncAfter(deadline: .now() + HandOverTiming.grace) {
            launchFinished = true
            quitWhenDone()
        }
    }

    private static func quitWhenDone() {
        guard launchFinished, pendingHandOvers == 0 else { return }
        NSApp.terminate(nil)
    }
}

private enum HandOverTiming {
    /// Files opened from Finder can arrive just after launch finishes.
    static let grace: TimeInterval = 0.5
}
