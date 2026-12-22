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
    /// Set while the last session is unreadable and still in the store's
    /// folder, where saving would overwrite it.
    private var unreadableSessionInPlace = false
    private let report: @MainActor (SessionProblem) -> Void

    init(
        store: SessionStore = .standard(appName: AppIdentity.name),
        report: @escaping @MainActor (SessionProblem) -> Void = SessionAlert.show
    ) {
        self.store = store
        self.report = report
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

    /// Returns false when the session, and so unsaved text, could not be saved.
    @discardableResult
    func saveNow() -> Bool {
        // A copy handing over to the running one never writes the shared session.
        guard !isTerminating, !SingleInstance.isHandingOver else { return true }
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
            if unreadableSessionInPlace { try moveUnreadableSessionAside() }
            try store.save(session, unsavedTexts: unsaved)
            return true
        } catch {
            NSLog("Brud Text: could not save the session: %@", "\(error)")
            return false
        }
    }

    /// Saves the session and lets the app quit without asking about unsaved
    /// documents: their text is in the session and comes back at launch.
    /// Returns false, with the documents still edited, when saving failed.
    @discardableResult
    func prepareToTerminate() -> Bool {
        guard !isTerminating else { return true }
        guard saveNow() else { return false }
        isTerminating = true
        for document in NSDocumentController.shared.documents where document.isDocumentEdited {
            document.updateChangeCount(.changeCleared)
        }
        return true
    }

    private func moveUnreadableSessionAside() throws {
        let backup = try store.moveAside()
        unreadableSessionInPlace = false
        report(.movedAside(backup: backup))
    }

    /// Keeps the files of a session that can't be read: they may hold the
    /// only copy of unsaved text.
    private func keepUnreadableSession() {
        unreadableSessionInPlace = true
        do {
            try moveUnreadableSessionAside()
        } catch {
            NSLog("Brud Text: could not move the unreadable session: %@", "\(error)")
            report(.leftInPlace(folder: store.folder))
        }
    }

    /// Reopens the saved session. Returns false when there was nothing to restore.
    func restore() -> Bool {
        guard !SingleInstance.isHandingOver else { return false }
        let session: Session?
        do {
            session = try store.load()
        } catch {
            NSLog("Brud Text: could not read the session: %@", "\(error)")
            keepUnreadableSession()
            return false
        }
        if let folderPath = session?.folderPath, FileManager.default.fileExists(atPath: folderPath) {
            WorkspaceController.shared.open(folder: URL(fileURLWithPath: folderPath))
        }
        var restoredAny = false
        for listed in session?.documents ?? [] {
            var saved = listed
            if let path = saved.filePath,
               (NSDocumentController.shared as? DocumentController)?.opening
                   .contains(DocumentController.key(URL(fileURLWithPath: path))) == true
            {
                // Still opening: that document takes this tab when it is read.
                tabsAwaitingOpen[DocumentController.key(URL(fileURLWithPath: path))] = saved
                restoredAny = true
            } else if let open = alreadyOpen(saved) {
                let unsavedText = takeDraft(of: &saved)
                open.adoptSessionTab(sessionID: saved.id, unsavedText: unsavedText)
                restoredAny = true
            } else if let document = reopen(&saved) {
                NSDocumentController.shared.addDocument(document)
                document.makeWindowControllers()
                document.showWindows()
                document.restoreSelection(location: saved.selectionLocation, length: saved.selectionLength)
                restoredAny = true
            }
        }
        reportUnreadableDrafts()
        return restoredAny
    }

    /// The folder of each draft that couldn't be read, until the person is told.
    private var unreadableDraftFolders: [URL] = []

    /// The unsaved text of a saved tab. A draft that can't be read is moved
    /// out of the session, and the tab gets a new identity, so that saving
    /// can neither delete the draft nor write over it.
    private func takeDraft(of saved: inout SessionDocument) -> String? {
        guard saved.hasUnsavedText else { return nil }
        do {
            return try store.unsavedText(for: saved.id)
        } catch {
            NSLog("Brud Text: could not read the unsaved text of tab %@: %@", saved.id.uuidString, "\(error)")
        }
        let title = saved.filePath.map { URL(fileURLWithPath: $0).lastPathComponent } ?? String(localized: "Untitled")
        do {
            try store.moveDraftAside(for: saved.id, title: title)
            unreadableDraftFolders.append(store.unreadableDraftsFolder)
        } catch {
            // The store never deletes a draft it can't read, so it stays there.
            NSLog("Brud Text: could not move the draft of tab %@: %@", saved.id.uuidString, "\(error)")
            unreadableDraftFolders.append(store.buffersFolder)
        }
        saved.id = UUID()
        return nil
    }

    /// Says once where unreadable drafts are, however many there were.
    private func reportUnreadableDrafts() {
        let countByFolder = Dictionary(unreadableDraftFolders.map { ($0, 1) }, uniquingKeysWith: +)
        unreadableDraftFolders = []
        for (folder, count) in countByFolder {
            report(.draftsKept(count: count, folder: folder))
        }
    }

    /// Saved tabs whose file was still opening during restore.
    private var tabsAwaitingOpen: [URL: SessionDocument] = [:]

    /// A file the launch opened has been read: it takes its saved tab.
    func finishedOpening(_ document: TextDocument) {
        guard let url = document.fileURL, var saved = tabsAwaitingOpen.removeValue(forKey: DocumentController.key(url))
        else { return }
        let unsavedText = takeDraft(of: &saved)
        document.adoptSessionTab(sessionID: saved.id, unsavedText: unsavedText)
        reportUnreadableDrafts()
    }

    /// The document this launch already opened for the saved tab's file, if
    /// any: restoring it again would give two editable copies of one file.
    private func alreadyOpen(_ saved: SessionDocument) -> TextDocument? {
        guard let path = saved.filePath else { return nil }
        return (NSDocumentController.shared as? DocumentController)?.existingDocument(for: URL(fileURLWithPath: path))
            as? TextDocument
    }

    /// The saved file with any unsaved text on top; a missing file with
    /// unsaved text comes back as a new document holding that text.
    private func reopen(_ saved: inout SessionDocument) -> TextDocument? {
        let unsavedText = takeDraft(of: &saved)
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
