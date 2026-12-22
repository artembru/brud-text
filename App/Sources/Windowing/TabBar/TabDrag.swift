import AppKit

/// Where a dragged tab lands: the decisions, kept apart from the views so
/// they can be tested. Points are in screen coordinates unless a name says
/// otherwise.
enum TabDrag {
    /// Private to Brud Text, so no other app and no text view accepts a tab.
    static let pasteboardType = NSPasteboard.PasteboardType("com.brudastov.brudtext.tab")

    /// The gap between tabs nearest to `offset` in the strip: 0 is before the first
    /// tab, `count` after the last.
    static func gap(atOffset offset: CGFloat, tabWidth: CGFloat, count: Int) -> Int {
        guard tabWidth > 0 else { return count }
        return min(max(Int((offset / tabWidth).rounded()), 0), count)
    }

    /// The index a tab ends up at when it is dropped in a gap of its own strip.
    static func index(movingFrom index: Int, toGap gap: Int) -> Int {
        gap > index ? gap - 1 : gap
    }

    /// The area in which a tab stays in its window: the strip's row across the
    /// whole window, and a little above and below it for an unsteady hand.
    static func stayZone(strip: NSRect, window: NSRect) -> NSRect {
        NSRect(
            x: window.minX,
            y: strip.minY - TabDragLayout.detachDistance,
            width: window.width,
            height: strip.height + 2 * TabDragLayout.detachDistance
        )
    }

    /// The frame of a window made from a dragged-out tab: the size it had,
    /// with its tab under the pointer, moved and if need be shrunk to be fully
    /// on the screen. `grab` is where the tab was held, from its left edge.
    static func detachedFrame(size: NSSize, pointer: NSPoint, grab: CGFloat, visible: NSRect) -> NSRect {
        let width = min(size.width, visible.width)
        let height = min(size.height, visible.height)
        let left = pointer.x - TabBarLayout.leadingInset - grab
        let bottom = pointer.y + TabBarLayout.height / 2 - height
        return NSRect(
            x: min(max(left, visible.minX), visible.maxX - width).rounded(),
            y: min(max(bottom, visible.minY), visible.maxY - height).rounded(),
            width: width,
            height: height
        )
    }
}

enum TabDragLayout {
    /// How far above or below the strip a tab must go to leave its window.
    static let detachDistance: CGFloat = 20
    static let markerWidth: CGFloat = 2
    static let markerInset: CGFloat = 8
    /// The dragged tab's place in the strip, while it is being dragged.
    static let draggedAlpha: CGFloat = 0.35
    static let imageCornerRadius: CGFloat = 6
}
