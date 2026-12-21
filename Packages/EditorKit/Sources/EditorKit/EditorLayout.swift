import Foundation

/// Layout constants for the editor view.
enum EditorLayout {
    static let textInset = NSSize(width: 8, height: 10)
    /// Line numbers are set slightly smaller than the text.
    static let gutterFontScale: CGFloat = 0.85
    /// Rich mode block quotes: the bar's distance from the margin and width.
    static let quoteBarInset: CGFloat = 4
    static let quoteBarWidth: CGFloat = 3
    /// Space between an image's line and the image (matches the styler's gap).
    static let imageGap: CGFloat = 6
    /// Above this many UTF-16 units highlighting is off, so typing never waits
    /// on a parse. Background parsing for large files can lift it later.
    static let highlightingLimit = 5_000_000
}
