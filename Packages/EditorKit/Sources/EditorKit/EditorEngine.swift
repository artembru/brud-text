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
    /// The folder of the open file; rich mode resolves relative image paths
    /// against it. nil for a document never saved.
    var documentFolder: URL? { get set }
    /// The line break Return inserts: "\n", "\r\n" or "\r".
    var lineEnding: String { get set }

    func apply(_ theme: Theme)
    /// Makes the editor the window's first responder.
    func focus()
}
