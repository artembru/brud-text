import AppKit

/// Colours and fonts for the editor. Every colour comes from a `ColorToken`,
/// so one theme serves both light and dark appearance.
public struct Theme {
    public var editorFont: NSFont
    public var textColor: NSColor
    public var backgroundColor: NSColor
    public var insertionPointColor: NSColor
    public var selectionColor: NSColor
    public var lineNumberColor: NSColor
    public var currentLineNumberColor: NSColor
    public var currentLineBackground: NSColor

    public init(
        editorFont: NSFont,
        textColor: NSColor,
        backgroundColor: NSColor,
        insertionPointColor: NSColor,
        selectionColor: NSColor,
        lineNumberColor: NSColor,
        currentLineNumberColor: NSColor,
        currentLineBackground: NSColor
    ) {
        self.editorFont = editorFont
        self.textColor = textColor
        self.backgroundColor = backgroundColor
        self.insertionPointColor = insertionPointColor
        self.selectionColor = selectionColor
        self.lineNumberColor = lineNumberColor
        self.currentLineNumberColor = currentLineNumberColor
        self.currentLineBackground = currentLineBackground
    }

    /// The brand theme: system monospaced font and the brand colour tokens.
    @MainActor
    public static func standard() -> Theme {
        Theme(
            editorFont: .monospacedSystemFont(ofSize: ThemeDefaults.editorFontSize, weight: .regular),
            textColor: ColorToken.ink.color,
            backgroundColor: ColorToken.background.color,
            insertionPointColor: ColorToken.ink.color,
            selectionColor: ColorToken.selection.color,
            lineNumberColor: ColorToken.ink3.color,
            currentLineNumberColor: ColorToken.ink.color,
            currentLineBackground: ColorToken.ink.color.withAlphaComponent(ThemeDefaults.currentLineAlpha)
        )
    }
}
