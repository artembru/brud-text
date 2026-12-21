import CoreGraphics

/// Default values for theme settings, kept in one place.
public enum ThemeDefaults {
    public static let editorFontSize: CGFloat = 13
    /// Strength of the current-line highlight over the text background.
    public static let currentLineAlpha: CGFloat = 0.05
    /// Rich mode body text, in the proportional system font.
    public static let richBodyFontSize: CGFloat = 15
    /// Heading sizes as multiples of the rich body size, levels 1 to 6.
    public static let headingScales: [CGFloat] = [1.75, 1.45, 1.25, 1.1, 1.0, 1.0]
    /// Extra space between lines in rich mode, in points.
    public static let richLineSpacing: CGFloat = 3
}
