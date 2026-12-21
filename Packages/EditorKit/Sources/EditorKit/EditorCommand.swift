import Foundation

/// Menu actions the editor answers through the responder chain. The app's
/// menu uses these selectors so it never needs the text view's type.
public enum EditorCommand {
    public static let toggleLineNumbers = #selector(EditorTextView.toggleLineNumbers(_:))
    public static let toggleSoftWrap = #selector(EditorTextView.toggleSoftWrap(_:))
    public static let shiftRight = #selector(EditorTextView.shiftRight(_:))
    public static let shiftLeft = #selector(EditorTextView.shiftLeft(_:))
    public static let toggleRichMode = #selector(EditorTextView.toggleRichMode(_:))
    public static let moveBlockUp = #selector(EditorTextView.moveBlockUp(_:))
    public static let moveBlockDown = #selector(EditorTextView.moveBlockDown(_:))
    public static let addCursorAbove = #selector(EditorTextView.addCursorAbove(_:))
    public static let addCursorBelow = #selector(EditorTextView.addCursorBelow(_:))
    public static let addNextOccurrence = #selector(EditorTextView.addNextOccurrence(_:))
    public static let selectAllOccurrences = #selector(EditorTextView.selectAllOccurrences(_:))
    public static let splitSelectionIntoLines = #selector(EditorTextView.splitSelectionIntoLines(_:))
    public static let toggleBold = #selector(EditorTextView.toggleBold(_:))
    public static let toggleItalic = #selector(EditorTextView.toggleItalic(_:))
    public static let toggleInlineCode = #selector(EditorTextView.toggleInlineCode(_:))
    public static let insertLink = #selector(EditorTextView.insertLink(_:))
    public static let toggleTaskItem = #selector(EditorTextView.toggleTaskItem(_:))
    /// The menu item's tag is the level: 1 to 6, or 0 for body text.
    public static let setHeadingLevel = #selector(EditorTextView.setHeadingLevel(_:))
    public static let toggleComment = #selector(EditorTextView.toggleComment(_:))
    public static let duplicateLine = #selector(EditorTextView.duplicateLine(_:))
    public static let moveLineUp = #selector(EditorTextView.moveLineUp(_:))
    public static let moveLineDown = #selector(EditorTextView.moveLineDown(_:))

    /// Commands that only make sense in Markdown.
    static let markdownOnly: Set<Selector> = [
        toggleBold, toggleItalic, toggleInlineCode, insertLink, toggleTaskItem, setHeadingLevel,
    ]
}
