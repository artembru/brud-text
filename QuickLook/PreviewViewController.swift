import AppKit
import EditorKit
import QuickLookUI
import ThemeKit
import WorkspaceKit

/// The Finder preview (Space on a file): the editor itself, read-only.
/// Markdown shows in rich mode, so code blocks are highlighted by language;
/// code files show with highlighting and line numbers. No web view.
final class PreviewViewController: NSViewController, QLPreviewingController {
    private let engine = TextViewEngine(theme: .standard())

    override func loadView() {
        view = engine.view
        preferredContentSize = PreviewLayout.size
    }

    func preparePreviewOfFile(at url: URL) async throws {
        let decoded = try TextFileCodec.decode(Data(contentsOf: url))
        let text = decoded.text as NSString
        let isTruncated = text.length > PreviewLayout.characterLimit
        engine.text = isTruncated
            ? text.substring(with: text.rangeOfComposedCharacterSequences(
                for: NSRange(location: 0, length: PreviewLayout.characterLimit)
            )) + "\n\n" + String(localized: "Preview shows the start of this file. Open it to see all of it.")
            : decoded.text
        engine.showsMinimap = false
        engine.language = EditorLanguage(fileName: url.lastPathComponent)
        engine.isEditable = false // a light, look-only view: no caret, selection or clicks
        if engine.isRichModeAvailable {
            engine.showsLineNumbers = false
            engine.mode = .rich
        }
        engine.scrollToTop()
    }
}

private enum PreviewLayout {
    static let size = NSSize(width: 760, height: 900)
    /// Longer files are cut so previews stay fast and small.
    static let characterLimit = 200_000
}
