import AppKit

/// The app's document controller. Quitting reviews unsaved documents here
/// first, before any window closes, so this is where the session is saved;
/// the unsaved text then comes back at launch instead of asking to save.
final class DocumentController: NSDocumentController {
    override func reviewUnsavedDocuments(
        withAlertTitle title: String?,
        cancellable: Bool,
        delegate: Any?,
        didReviewAllSelector: Selector?,
        contextInfo: UnsafeMutableRawPointer?
    ) {
        if !SessionController.shared.prepareToTerminate(), hasEditedDocuments {
            // The documents are still edited, so AppKit's review asks about each.
            SessionAlert.show(.notSaved)
        }
        super.reviewUnsavedDocuments(
            withAlertTitle: title,
            cancellable: cancellable,
            delegate: delegate,
            didReviewAllSelector: didReviewAllSelector,
            contextInfo: contextInfo
        )
    }

    /// Files from Finder or `open` arrive here, not at the app delegate. A
    /// copy that is handing over to the running one passes them on.
    override func openDocument(
        withContentsOf url: URL,
        display displayDocument: Bool,
        completionHandler: @escaping (NSDocument?, Bool, (any Error)?) -> Void
    ) {
        guard SingleInstance.isHandingOver else {
            // The session may already have restored this file (with its
            // unsaved text): show that tab instead of opening a second copy.
            if let open = existingDocument(for: url) {
                if displayDocument { open.showWindows() }
                return completionHandler(open, true, nil)
            }
            let key = Self.key(url)
            opening.insert(key)
            return super
                .openDocument(withContentsOf: url, display: displayDocument) { [weak self] document, wasOpen, error in
                    self?.opening.remove(key)
                    if let document = document as? TextDocument { SessionController.shared.finishedOpening(document) }
                    completionHandler(document, wasOpen, error)
                }
        }
        SingleInstance.handOver([url])
        completionHandler(nil, false, CocoaError(.userCancelled))
    }

    /// Opens files as tabs of one window, after its tab in front and in the
    /// order given. A file that is already open is shown where it is.
    func open(_ files: [URL], asTabsOf window: NSWindow?) async {
        var neighbour = window
        for file in files {
            do {
                let (document, _) = try await openDocument(withContentsOf: file, display: false)
                if document.windowControllers.isEmpty {
                    document.makeWindowControllers()
                    let controller = document.windowControllers.first as? EditorWindowController
                    controller?.tabNeighbour = neighbour
                    neighbour = controller?.window ?? neighbour
                }
                document.showWindows()
            } catch {
                NSApp.presentError(error)
            }
        }
    }

    /// Files whose opening has started but not finished. Launch opens can
    /// still be reading when the session restores.
    private(set) var opening: Set<URL> = []

    /// One spelling of a file's path, for comparing documents.
    static func key(_ url: URL) -> URL {
        url.standardizedFileURL.resolvingSymlinksInPath()
    }

    /// An open document for the same file, however the path is spelled.
    func existingDocument(for url: URL) -> NSDocument? {
        documents.first { $0.fileURL.map(Self.key) == Self.key(url) }
    }
}
