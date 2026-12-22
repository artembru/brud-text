import AppKit

/// Something about the session the person must know, because unsaved text
/// depends on it.
enum SessionProblem {
    /// Quitting can't keep unsaved text for the next launch.
    case notSaved
}

@MainActor
enum SessionAlert {
    /// Shows nothing in the test host, where nobody could dismiss it.
    static func show(_ problem: SessionProblem) {
        guard ProcessInfo.processInfo.environment["XCTestConfigurationFilePath"] == nil else { return }
        let alert = NSAlert()
        alert.alertStyle = .warning
        switch problem {
        case .notSaved:
            alert.messageText = String(localized: "Brud Text can’t keep your unsaved text for next time")
            alert.informativeText = String(
                localized: "Saving the open tabs failed. Save the documents you want to keep before quitting."
            )
        }
        alert.addButton(withTitle: String(localized: "OK"))
        alert.runModal()
    }
}
