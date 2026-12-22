import AppKit
import EditorKit
import QuickLookUI
import ThemeKit
import WorkspaceKit

/// The Finder preview (Space on a file): the editor itself, read-only.
/// Markdown shows in rich mode and code in the editor's colours, always on:
/// the sandbox can't read the app's Syntax Colors setting. No web view.
final class PreviewViewController: NSViewController, QLPreviewingController {
    private let engine = TextViewEngine(theme: .standard())
    private var hasAppeared = false

    override func loadView() {
        view = engine.view
        preferredContentSize = PreviewLayout.size
    }

    /// Quick Look sizes the panel after the text is in, which can leave a long
    /// file scrolled a little way down.
    override func viewDidLayout() {
        super.viewDidLayout()
        if !hasAppeared { engine.scrollToTop() }
    }

    override func viewDidAppear() {
        super.viewDidAppear()
        engine.scrollToTop()
        hasAppeared = true
    }

    func preparePreviewOfFile(at url: URL) async throws {
        let start = try PreviewText(contentsOf: url, characterLimit: PreviewLayout.characterLimit)
        let note = String(localized: "Preview shows the start of this file. Open it to see all of it.")
        engine.showPreview(
            of: start.isTruncated ? start.text + "\n\n" + note : start.text,
            language: EditorLanguage(fileName: url.lastPathComponent)
        )
    }
}

private enum PreviewLayout {
    static let size = NSSize(width: 760, height: 900)
    /// Longer files are cut so previews stay fast and small.
    static let characterLimit = 200_000
}
