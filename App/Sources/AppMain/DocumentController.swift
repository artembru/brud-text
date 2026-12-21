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
        SessionController.shared.prepareToTerminate()
        super.reviewUnsavedDocuments(
            withAlertTitle: title,
            cancellable: cancellable,
            delegate: delegate,
            didReviewAllSelector: didReviewAllSelector,
            contextInfo: contextInfo
        )
    }
}
