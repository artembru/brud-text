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
    /// Markdown markers, delimiters and URLs in source mode.
    public var syntaxMarkerColor: NSColor
    /// Code spans and code blocks in source mode.
    public var syntaxCodeColor: NSColor
    /// Colours for code; false shows it in greys (View ▸ Syntax Colors).
    public var usesSyntaxColors = true
    /// Rich mode: body text, code, and the background behind code.
    public var richBodyFont: NSFont
    public var richCodeFont: NSFont
    public var richCodeBackground: NSColor
    /// Extra space between rich mode lines as a share of the font size.
    public var richLineSpacingRatio = ThemeDefaults.richLineSpacingRatio
    /// The widest rich mode column, in ems of the body font.
    public var richMaxLineWidthEms = ThemeDefaults.richMaxLineWidthEms

    public init(
        editorFont: NSFont,
        textColor: NSColor,
        backgroundColor: NSColor,
        insertionPointColor: NSColor,
        selectionColor: NSColor,
        lineNumberColor: NSColor,
        currentLineNumberColor: NSColor,
        currentLineBackground: NSColor,
        syntaxMarkerColor: NSColor,
        syntaxCodeColor: NSColor,
        richBodyFont: NSFont,
        richCodeFont: NSFont,
        richCodeBackground: NSColor
    ) {
        self.editorFont = editorFont
        self.textColor = textColor
        self.backgroundColor = backgroundColor
        self.insertionPointColor = insertionPointColor
        self.selectionColor = selectionColor
        self.lineNumberColor = lineNumberColor
        self.currentLineNumberColor = currentLineNumberColor
        self.currentLineBackground = currentLineBackground
        self.syntaxMarkerColor = syntaxMarkerColor
        self.syntaxCodeColor = syntaxCodeColor
        self.richBodyFont = richBodyFont
        self.richCodeFont = richCodeFont
        self.richCodeBackground = richCodeBackground
    }

    /// Extra space between rich mode lines, in points.
    public var richLineSpacing: CGFloat {
        (richBodyFont.pointSize * richLineSpacingRatio).rounded()
    }

    /// The widest rich mode text column, in points.
    public var richMaxLineWidth: CGFloat {
        richBodyFont.pointSize * richMaxLineWidthEms
    }

    /// The heading font for `level` (1 to 6) in rich mode.
    public func headingFont(level: Int) -> NSFont {
        let scales = ThemeDefaults.headingScales
        let scale = scales[min(max(level, 1), scales.count) - 1]
        let size = richBodyFont.pointSize * scale
        // A chosen body font gets bold headings in its own family.
        guard richBodyFont.familyName?.hasPrefix(".") == false else {
            return .systemFont(ofSize: size, weight: level <= 2 ? .bold : .semibold)
        }
        return NSFontManager.shared.convert(richBodyFont.withSize(size), toHaveTrait: .boldFontMask)
    }

    /// The brand theme: system monospaced font and the brand colour tokens,
    /// at the given sizes (Settings changes them).
    @MainActor
    public static func standard(
        editorFontSize: CGFloat = ThemeDefaults.editorFontSize,
        richFontSize: CGFloat = ThemeDefaults.richBodyFontSize,
        fonts: FontChoice = FontChoice(),
        usesSyntaxColors: Bool = true
    ) -> Theme {
        let editorFont = fonts.font(family: fonts.sourceFamily, size: editorFontSize)
            ?? .monospacedSystemFont(ofSize: editorFontSize, weight: .regular)
        let codeSize = richFontSize * 0.88
        var theme = Theme(
            editorFont: editorFont,
            textColor: ColorToken.ink.color,
            backgroundColor: ColorToken.background.color,
            insertionPointColor: ColorToken.ink.color,
            selectionColor: ColorToken.selection.color,
            lineNumberColor: ColorToken.ink3.color,
            currentLineNumberColor: ColorToken.ink.color,
            currentLineBackground: ColorToken.ink.color.withAlphaComponent(ThemeDefaults.currentLineAlpha),
            syntaxMarkerColor: ColorToken.ink3.color,
            syntaxCodeColor: ColorToken.ink2.color,
            richBodyFont: fonts.font(family: fonts.richFamily, size: richFontSize) ?? .systemFont(ofSize: richFontSize),
            richCodeFont: fonts.font(family: fonts.sourceFamily, size: codeSize)
                ?? .monospacedSystemFont(ofSize: codeSize, weight: .regular),
            richCodeBackground: ColorToken.selection.color
        )
        theme.usesSyntaxColors = usesSyntaxColors
        theme.richLineSpacingRatio = fonts.richLineSpacingRatio
        theme.richMaxLineWidthEms = fonts.richMaxLineWidthEms
        return theme
    }
}
