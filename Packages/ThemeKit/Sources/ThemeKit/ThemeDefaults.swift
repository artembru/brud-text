import CoreGraphics

/// Default values for theme settings, kept in one place.
public enum ThemeDefaults {
    public static let editorFontSize: CGFloat = 13
    /// Strength of the current-line highlight over the text background.
    public static let currentLineAlpha: CGFloat = 0.05
    /// Rich mode body text, in the proportional system font. Rich mode is for
    /// reading, so it is larger than the source font.
    public static let richBodyFontSize: CGFloat = 16
    /// Heading sizes as multiples of the rich body size, levels 1 to 6.
    public static let headingScales: [CGFloat] = [1.75, 1.45, 1.25, 1.1, 1.0, 1.0]
    /// Extra space between rich mode lines as a share of the font size. The
    /// system font's own line is about 1.2 em, so 0.3 gives about 1.5.
    public static let richLineSpacingRatio: CGFloat = 0.3
    /// The widest a rich mode text column gets, in ems of the body font:
    /// about 70 characters, an easy line length to read.
    public static let richMaxLineWidthEms: CGFloat = 36
}
