import AppKit
import WorkspaceKit

/// Keeps the session file current and restores it at launch, so every tab
/// and its unsaved text survive quitting, a crash or a power cut.
@MainActor
final class SessionController {
    static let shared = SessionController()

    private let store: SessionStore
    private var saveScheduled = false
    private var isTerminating = false

    init(store: SessionStore = .standard()) {
        self.store = store
    }

    /// Saves a moment after the last change, so typing is not slowed by disk writes.
    func scheduleSave() {
        guard !saveScheduled, !isTerminating else { return }
        saveScheduled = true
        DispatchQueue.main.asyncAfter(deadline: .now() + SessionTiming.saveDelay) { [weak self] in
            guard let self else { return }
            saveScheduled = false
            saveNow()
        }
    }

    func saveNow() {
        guard !isTerminating else { return }
        // An empty new note nobody typed in is not worth bringing back.
        let documents = documentsInTabOrder().filter { $0.fileURL != nil || $0.isDocumentEdited }
        let session = Session(
            documents: documents.map(\.sessionDocument),
            folderPath: WorkspaceController.shared.folder?.path
        )
        let unsaved = Dictionary(
            documents.filter(\.isDocumentEdited).map { ($0.sessionID, $0.currentText) },
            uniquingKeysWith: { first, _ in first }
        )
        do {
            try store.save(session, unsavedTexts: unsaved)
        } catch {
            NSLog("Brud Text: could not save the session: %@", "\(error)")
        }
    }

    /// Saves the session and lets the app quit without asking about unsaved
    /// documents: their text is in the session and comes back at launch.
    func prepareToTerminate() {
        guard !isTerminating else { return }
        saveNow()
        isTerminating = true
        for document in NSDocumentController.shared.documents where document.isDocumentEdited {
            document.updateChangeCount(.changeCleared)
        }
    }

    /// Reopens the saved session. Returns false when there was nothing to restore.
    func restore() -> Bool {
        let session: Session?
        do {
            session = try store.load()
        } catch {
            NSLog("Brud Text: could not read the session: %@", "\(error)")
            return false
        }
        if let folderPath = session?.folderPath, FileManager.default.fileExists(atPath: folderPath) {
            WorkspaceController.shared.open(folder: URL(fileURLWithPath: folderPath))
        }
        var restoredAny = false
        for saved in session?.documents ?? [] {
            if let open = alreadyOpen(saved) {
                let unsavedText = saved.hasUnsavedText ? store.unsavedText(for: saved.id) : nil
                open.adoptSessionTab(sessionID: saved.id, unsavedText: unsavedText)
                restoredAny = true
            } else if let document = reopen(saved) {
                NSDocumentController.shared.addDocument(document)
                document.makeWindowControllers()
                document.showWindows()
                document.restoreSelection(location: saved.selectionLocation, length: saved.selectionLength)
                restoredAny = true
            }
        }
        return restoredAny
    }

    /// The document this launch already opened for the saved tab's file, if
    /// any: restoring it again would give two editable copies of one file.
    private func alreadyOpen(_ saved: SessionDocument) -> TextDocument? {
        guard let path = saved.filePath else { return nil }
        let savedURL = URL(fileURLWithPath: path).standardizedFileURL.resolvingSymlinksInPath()
        return NSDocumentController.shared.documents.lazy.compactMap { $0 as? TextDocument }.first { document in
            document.fileURL?.standardizedFileURL.resolvingSymlinksInPath() == savedURL
        }
    }

    /// The saved file with any unsaved text on top; a missing file with
    /// unsaved text comes back as a new document holding that text.
    private func reopen(_ saved: SessionDocument) -> TextDocument? {
        let unsavedText = saved.hasUnsavedText ? store.unsavedText(for: saved.id) : nil
        var document: TextDocument?
        if let path = saved.filePath, FileManager.default.fileExists(atPath: path) {
            document = try? TextDocument(contentsOf: URL(fileURLWithPath: path), ofType: DocumentType.plainText)
        }
        if document == nil, unsavedText != nil {
            document = try? NSDocumentController.shared.makeUntitledDocument(ofType: DocumentType.plainText)
                as? TextDocument
        }
        document?.restore(sessionID: saved.id, unsavedText: unsavedText)
        return document
    }

    /// Documents in the order of their tabs, then any in other windows.
    private func documentsInTabOrder() -> [TextDocument] {
        let all = NSDocumentController.shared.documents.compactMap { $0 as? TextDocument }
        var ordered: [TextDocument] = []
        for window in NSApp.orderedWindows {
            for tab in window.tabbedWindows ?? [window] {
                if let document = tab.windowController?.document as? TextDocument,
                   !ordered.contains(where: { $0 === document })
                {
                    ordered.append(document)
                }
            }
        }
        return ordered + all.filter { document in !ordered.contains { $0 === document } }
    }
}

private enum SessionTiming {
    static let saveDelay: TimeInterval = 1
}
