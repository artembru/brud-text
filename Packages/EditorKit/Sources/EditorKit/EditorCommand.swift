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
}
