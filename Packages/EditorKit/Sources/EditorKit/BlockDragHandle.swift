import AppKit
import MarkdownKit

/// The grip beside the block under the pointer in rich mode. Clicking it
/// selects the block; dragging it moves the block among its siblings.
@MainActor
final class BlockDragHandle {
    private unowned let textView: NSTextView
    /// The movable blocks right now; empty when the document has none.
    var blocks: () -> [MarkdownBlock] = { [] }
    /// Moves the block at an offset by a number of sibling positions, as one undo step.
    var move: (_ offset: Int, _ positions: Int) -> Void = { _, _ in }
    var color: NSColor = .tertiaryLabelColor

    private(set) var hovered: MarkdownBlock?
    private var dropLineY: CGFloat?

    init(textView: NSTextView) {
        self.textView = textView
    }

    // MARK: Hover

    func pointerMoved(to point: NSPoint) {
        let block = block(atY: point.y)
        guard block != hovered else { return }
        if let old = hovered { textView.setNeedsDisplay(handleRect(for: old).insetBy(dx: -2, dy: -2)) }
        hovered = block
        if let block { textView.setNeedsDisplay(handleRect(for: block).insetBy(dx: -2, dy: -2)) }
    }

    func pointerExited() {
        if let old = hovered { textView.setNeedsDisplay(handleRect(for: old).insetBy(dx: -2, dy: -2)) }
        hovered = nil
    }

    func draw() {
        if let hovered, let image = NSImage(systemSymbolName: "line.3.horizontal", accessibilityDescription: nil)?
            .withSymbolConfiguration(.init(pointSize: 11, weight: .medium).applying(.init(paletteColors: [color])))
        {
            let rect = handleRect(for: hovered)
            image.draw(in: NSRect(
                x: rect.midX - image.size.width / 2,
                y: rect.midY - image.size.height / 2,
                width: image.size.width,
                height: image.size.height
            ))
        }
        if let dropLineY {
            color.setFill()
            NSRect(x: textView.textContainerOrigin.x, y: dropLineY - 1, width: textView.bounds.width, height: 2).fill()
        }
    }

    // MARK: Click and drag

    /// Takes a mouse-down on the handle; returns false when the click is
    /// elsewhere, so the text view handles it as usual.
    func mouseDown(_ event: NSEvent) -> Bool {
        let point = textView.convert(event.locationInWindow, from: nil)
        guard let block = hovered, handleRect(for: block).insetBy(dx: -4, dy: -4).contains(point),
              let window = textView.window
        else { return false }
        var target: Int?
        while let next = window.nextEvent(matching: [.leftMouseDragged, .leftMouseUp, .keyDown]) {
            if next.type == .keyDown, next.keyCode == 53 { target = nil; break } // Escape cancels
            if next.type == .leftMouseUp { break }
            textView.autoscroll(with: next)
            target = dropTarget(for: block, at: textView.convert(next.locationInWindow, from: nil))
            textView.needsDisplay = true
        }
        dropLineY = nil
        textView.needsDisplay = true
        if let target, target != 0 {
            move(block.location, target)
        } else if target == nil, event.clickCount == 1 {
            textView.setSelectedRange(block.range) // a click without a drag selects the block
        }
        return true
    }

    /// How many sibling positions the drop at `point` moves the block, and
    /// where to draw the insertion line.
    private func dropTarget(for block: MarkdownBlock, at point: NSPoint) -> Int? {
        let siblings = blocks().filter { $0.group == block.group }
        guard let from = siblings.firstIndex(of: block) else { return nil }
        let tops = siblings.map { lineRect(at: $0.location).minY }
        // The gap before sibling i is at tops[i]; the gap after the last is at its bottom.
        let lastBottom = siblings.last.map { lineRect(at: max($0.location, NSMaxRange($0.range) - 1)).maxY } ?? 0
        let gaps = tops + [lastBottom]
        guard let gap = gaps.indices.min(by: { abs(gaps[$0] - point.y) < abs(gaps[$1] - point.y) }) else { return nil }
        dropLineY = gaps[gap]
        // Dropping in the gap just above or below itself is no move.
        return gap > from ? gap - from - 1 : gap - from
    }

    // MARK: Geometry

    private func block(atY verticalPosition: CGFloat) -> MarkdownBlock? {
        guard let layoutManager = textView.layoutManager, let container = textView.textContainer else { return nil }
        let point = NSPoint(
            x: textView.textContainerOrigin.x + 4,
            y: verticalPosition - textView.textContainerOrigin.y
        )
        let glyph = layoutManager.glyphIndex(for: point, in: container)
        let character = layoutManager.characterIndexForGlyph(at: glyph)
        return blocks().last { $0.location <= character && character < NSMaxRange($0.range) }
    }

    private func lineRect(at offset: Int) -> NSRect {
        guard let layoutManager = textView.layoutManager, offset < (textView.string as NSString).length else {
            return .zero
        }
        var rect = layoutManager.lineFragmentRect(
            forGlyphAt: layoutManager.glyphIndexForCharacter(at: offset),
            effectiveRange: nil
        )
        rect.origin.y += textView.textContainerOrigin.y
        return rect
    }

    private func handleRect(for block: MarkdownBlock) -> NSRect {
        let line = lineRect(at: block.location)
        let size = DragHandleLayout.size
        return NSRect(
            // The handle sits in the margin just left of the text column.
            x: textView.textContainerOrigin.x - DragHandleLayout.gutter + DragHandleLayout.margin,
            y: line.minY + (min(line.height, 24) - size) / 2,
            width: size,
            height: size
        )
    }
}

enum DragHandleLayout {
    /// The smallest left inset rich mode keeps for the handle.
    static let gutter: CGFloat = 28
    static let margin: CGFloat = 6
    static let size: CGFloat = 16
}
