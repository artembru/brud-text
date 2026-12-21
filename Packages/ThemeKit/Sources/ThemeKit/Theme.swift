import AppKit

/// Colours and fonts for the editor. Uses system colours so light and dark
/// appearance follow the system until F1 adds the real theme tokens.
public struct Theme {
    public var editorFont: NSFont
    public var textColor: NSColor
    public var backgroundColor: NSColor
    public var insertionPointColor: NSColor

    public init(editorFont: NSFont, textColor: NSColor, backgroundColor: NSColor, insertionPointColor: NSColor) {
        self.editorFont = editorFont
        self.textColor = textColor
        self.backgroundColor = backgroundColor
        self.insertionPointColor = insertionPointColor
    }

    /// The default theme: system monospaced font and system text colours.
    @MainActor
    public static func system() -> Theme {
        Theme(
            editorFont: .monospacedSystemFont(ofSize: ThemeDefaults.editorFontSize, weight: .regular),
            textColor: .textColor,
            backgroundColor: .textBackgroundColor,
            insertionPointColor: .textColor
        )
    }
}
