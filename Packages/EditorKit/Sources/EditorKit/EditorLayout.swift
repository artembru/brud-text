import Foundation

/// Layout constants for the editor view.
enum EditorLayout {
    /// The smallest area a click target gets (design checklist).
    static let minimumHitSize: CGFloat = 24

    static let textInset = NSSize(width: 8, height: 10)
    /// Line numbers are set slightly smaller than the text.
    static let gutterFontScale: CGFloat = 0.85
    /// Space between an image's line and the image (matches the styler's gap).
    static let imageGap: CGFloat = 6
    /// Above this many UTF-16 units highlighting is off, so typing never waits
    /// on a parse. Background parsing for large files can lift it later.
    static let highlightingLimit = 5_000_000
}

extension NSRect {
    /// This rect grown, about its centre, to at least the minimum hit size.
    var asHitArea: NSRect {
        insetBy(
            dx: -max(0, (EditorLayout.minimumHitSize - width) / 2),
            dy: -max(0, (EditorLayout.minimumHitSize - height) / 2)
        )
    }
}
