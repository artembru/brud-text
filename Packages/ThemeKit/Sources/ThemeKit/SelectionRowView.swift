import AppKit

/// A list row whose selection is the brand's grey instead of the system
/// accent colour, with the row's text kept in the normal ink. Lists return
/// it from `rowViewForRow` (or `rowViewForItem`).
public final class SelectionRowView: NSTableRowView {
    override public var isEmphasized: Bool {
        get { false } // keeps cell text dark instead of switching it to white
        set { _ = newValue }
    }

    override public func drawSelection(in _: NSRect) {
        guard selectionHighlightStyle != .none else { return }
        ColorToken.selection.color.setFill()
        let rect = bounds.insetBy(dx: SelectionRowLayout.inset, dy: 1)
        NSBezierPath(roundedRect: rect, xRadius: SelectionRowLayout.radius, yRadius: SelectionRowLayout.radius).fill()
    }
}

private enum SelectionRowLayout {
    static let inset: CGFloat = 4
    static let radius: CGFloat = 6
}
