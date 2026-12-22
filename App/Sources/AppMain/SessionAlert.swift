import AppKit

/// Something about the session the person must know, because unsaved text
/// depends on it.
enum SessionProblem {
    /// Quitting can't keep unsaved text for the next launch.
    case notSaved
    /// The last session couldn't be read; its files are now in `backup`.
    case movedAside(backup: URL)
    /// It couldn't be read or moved either; its files are still in `folder`.
    case leftInPlace(folder: URL)
    /// Some unsaved text couldn't be read; its files are kept in `folder`.
    case draftsKept(count: Int, folder: URL)
}

@MainActor
enum SessionAlert {
    /// Shows nothing in the test host, where nobody could dismiss it.
    static func show(_ problem: SessionProblem) {
        guard ProcessInfo.processInfo.environment["XCTestConfigurationFilePath"] == nil else { return }
        let alert = NSAlert()
        alert.alertStyle = .warning
        alert.messageText = title(of: problem)
        alert.informativeText = explanation(of: problem)
        alert.addButton(withTitle: String(localized: "OK"))
        let files = location(of: problem)
        if files != nil { alert.addButton(withTitle: String(localized: "Show in Finder")) }
        if alert.runModal() == .alertSecondButtonReturn, let files {
            NSWorkspace.shared.activateFileViewerSelecting([files])
        }
    }

    private static func title(of problem: SessionProblem) -> String {
        switch problem {
        case .notSaved: String(localized: "Brud Text can’t keep your unsaved text for next time")
        case .movedAside, .leftInPlace: String(localized: "Your last tabs couldn’t be restored")
        case .draftsKept: String(localized: "Some unsaved text couldn’t be restored")
        }
    }

    private static func explanation(of problem: SessionProblem) -> String {
        switch problem {
        case .notSaved:
            String(localized: "Saving the open tabs failed. Save the documents you want to keep before quitting.")
        case let .movedAside(backup):
            String(localized: """
            The saved session is damaged or from a newer version of Brud Text. Nothing was deleted: \
            it is in “\(backup.lastPathComponent)”, with any unsaved text in its “buffers” folder.
            """)
        case let .leftInPlace(folder):
            String(localized: """
            The saved session couldn’t be read or moved, so its files were left untouched in \
            “\(folder.path)”. Until they can be moved, open tabs and unsaved text won’t be kept when you quit.
            """)
        case let .draftsKept(count, folder):
            String(localized: """
            Unsaved changes in \(count) of your tabs couldn’t be read. Nothing was deleted: the files are in \
            “\(folder.path)”.
            """)
        }
    }

    private static func location(of problem: SessionProblem) -> URL? {
        switch problem {
        case .notSaved: nil
        case let .movedAside(backup): backup
        case let .leftInPlace(folder), let .draftsKept(_, folder): folder
        }
    }
}
