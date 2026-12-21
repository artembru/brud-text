import AppKit

/// View ▸ Show Invisible Characters: a dot for each space, an arrow for each
/// tab and a mark at each line end, drawn over the visible text only. The
/// text is unchanged.
extension EditorTextView {
    func drawInvisibles(in dirtyRect: NSRect) {
        guard showsInvisibles, !richModeState().isOn, let layoutManager, let textContainer else { return }
        let glyphs = layoutManager.glyphRange(forBoundingRect: dirtyRect, in: textContainer)
        let characters = layoutManager.characterRange(forGlyphRange: glyphs, actualGlyphRange: nil)
        let text = string as NSString
        let attributes: [NSAttributedString.Key: Any] = [
            .font: font ?? .monospacedSystemFont(ofSize: 12, weight: .regular),
            .foregroundColor: invisiblesColor,
        ]
        let origin = textContainerOrigin
        var index = characters.location
        while index < NSMaxRange(characters) {
            let mark: String? = switch text.character(at: index) {
            case 0x20: "·"
            case 0x09: "→"
            case 0x0A, 0x0D: "¬"
            default: nil
            }
            // "\r\n" is one line end: mark it once.
            let isSecondHalfOfCRLF = text.character(at: index) == 0x0A && index > 0 && text
                .character(at: index - 1) == 0x0D
            if let mark, !isSecondHalfOfCRLF {
                let glyph = layoutManager.glyphIndexForCharacter(at: index)
                let line = layoutManager.lineFragmentRect(forGlyphAt: glyph, effectiveRange: nil)
                let location = layoutManager.location(forGlyphAt: glyph)
                let point = NSPoint(x: origin.x + line.minX + location.x, y: origin.y + line.minY)
                (mark as NSString).draw(at: point, withAttributes: attributes)
            }
            index += 1
        }
    }
}
