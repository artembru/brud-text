import AppKit
import MarkdownKit
import QuickLookUI
import ThemeKit
import WorkspaceKit

/// The Finder preview (Space on a Markdown file): the file drawn the way rich
/// mode draws it, read-only, in a TextKit 1 text view. No web view.
final class PreviewViewController: NSViewController, QLPreviewingController {
    private let textView = RichTextView(usingTextLayoutManager: false)
    private let layoutDelegate = RichLayoutDelegate()

    override func loadView() {
        textView.isEditable = false
        textView.isSelectable = true
        textView.drawsBackground = true
        textView.backgroundColor = ColorToken.background.color
        textView.textContainerInset = PreviewLayout.inset
        textView.isVerticallyResizable = true
        textView.autoresizingMask = [.width]
        textView.textContainer?.widthTracksTextView = true
        textView.layoutManager?.delegate = layoutDelegate
        let theme = Theme.standard()
        textView.taskCheckboxColor = theme.syntaxCodeColor
        textView.quoteBarColor = theme.syntaxMarkerColor

        let scrollView = NSScrollView()
        scrollView.hasVerticalScroller = true
        scrollView.documentView = textView
        view = scrollView
        preferredContentSize = PreviewLayout.size
    }

    func preparePreviewOfFile(at url: URL) async throws {
        let decoded = try TextFileCodec.decode(Data(contentsOf: url))
        let rendering = try MarkdownPreview.render(decoded.text, theme: .standard())
        let text = NSMutableAttributedString(attributedString: rendering.text)
        if rendering.isTruncated {
            text.append(NSAttributedString(
                string: "\n\n" + String(localized: "Preview shows the start of this file. Open it to see all of it."),
                attributes: RichStyler.baseAttributes(.standard())
                    .merging([.foregroundColor: ColorToken.ink3.color]) { _, new in new }
            ))
        }
        textView.textStorage?.setAttributedString(text)
    }
}

private enum PreviewLayout {
    static let inset = NSSize(width: 24, height: 20)
    static let size = NSSize(width: 760, height: 900)
}
