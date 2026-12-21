import AppKit
import ThemeKit

/// One editor per open document. Hides the text system from the rest of the
/// app: no text-system type appears here. See docs/architecture/editor-api.md.
@MainActor
public protocol EditorEngine: AnyObject {
    /// The view to place in a window.
    var view: NSView { get }
    /// The full raw text. Setting it replaces the text without an undo step.
    var text: String { get set }
    /// The selection as a UTF-16 range into `text`.
    var selectedRange: NSRange { get set }
    /// Called after every edit the user makes.
    var onTextChange: (() -> Void)? { get set }
    /// The language to highlight. Plain text has no highlighting.
    var language: EditorLanguage { get set }
    /// Source or rich drawing. Rich is available only for highlighted
    /// Markdown; asking for it otherwise keeps source mode.
    var mode: EditorMode { get set }
    var isRichModeAvailable: Bool { get }
    /// Called after the mode or its availability changes (the menu, the
    /// title-bar toggle, a language change after Save As).
    var onModeChange: (() -> Void)? { get set }
    /// The folder of the open file; rich mode resolves relative image paths
    /// against it. nil for a document never saved.
    var documentFolder: URL? { get set }
    /// Line numbers in source mode (rich mode never shows them).
    var showsLineNumbers: Bool { get set }
    var wrapsLines: Bool { get set }
    /// The overview beside the text; it hides itself when the document fits.
    var showsMinimap: Bool { get set }
    /// False for read-only views such as the Finder preview.
    var isEditable: Bool { get set }
    /// What Shift Right inserts: a tab or a number of spaces.
    var indentUnit: String { get set }
    /// The line break Return inserts: "\n", "\r\n" or "\r".
    var lineEnding: String { get set }

    func apply(_ theme: Theme)
    /// Makes the editor the window's first responder.
    func focus()
    /// Shows the beginning of the document.
    func scrollToTop()
    /// The document for File ▸ Export As: Markdown as rich text without its
    /// markers, other text in the source font with its highlight colours.
    func exportDocument() throws -> NSAttributedString
}
