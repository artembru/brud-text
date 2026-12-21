import AppKit

/// Draws characters marked `.markdownHidden` as nothing (decision 0004 chose
/// TextKit 1 for this), and list
/// markers marked `.markdownBullet` as a bullet. The text and its offsets are
/// untouched.
public final class RichLayoutDelegate: NSObject, NSLayoutManagerDelegate {
    public func layoutManager( // swiftlint:disable:this function_parameter_count
        _ layoutManager: NSLayoutManager,
        shouldGenerateGlyphs glyphs: UnsafePointer<CGGlyph>,
        properties: UnsafePointer<NSLayoutManager.GlyphProperty>,
        characterIndexes: UnsafePointer<Int>,
        font: NSFont,
        forGlyphRange glyphRange: NSRange
    ) -> Int {
        RichGlyphs.generate(
            layoutManager,
            glyphs: glyphs,
            properties: properties,
            characterIndexes: characterIndexes,
            font: font,
            glyphRange: glyphRange
        )
    }

    public func layoutManager(
        _ layoutManager: NSLayoutManager,
        shouldUse action: NSLayoutManager.ControlCharacterAction,
        forControlCharacterAt charIndex: Int
    ) -> NSLayoutManager.ControlCharacterAction {
        RichGlyphs.controlCharacterAction(layoutManager, proposed: action, at: charIndex)
    }
}

enum RichGlyphs {
    /// Returns the number of glyphs set, or 0 to let the layout manager use
    /// its default glyphs when nothing in the run is hidden.
    static func generate( // swiftlint:disable:this function_parameter_count
        _ layoutManager: NSLayoutManager,
        glyphs: UnsafePointer<CGGlyph>,
        properties: UnsafePointer<NSLayoutManager.GlyphProperty>,
        characterIndexes: UnsafePointer<Int>,
        font: NSFont,
        glyphRange: NSRange
    ) -> Int {
        guard let storage = layoutManager.textStorage, glyphRange.length > 0,
              hasRichGlyphs(storage, characterIndexes: characterIndexes, count: glyphRange.length)
        else { return 0 }
        var changedProperties: [NSLayoutManager.GlyphProperty]?
        var changedGlyphs: [CGGlyph]?
        var run = NSRange(location: NSNotFound, length: 0)
        var attributes: [NSAttributedString.Key: Any] = [:]
        for index in 0 ..< glyphRange.length {
            let character = characterIndexes[index]
            guard character < storage.length else { continue }
            // One attribute lookup per run of equal attributes, not three per character.
            if !NSLocationInRange(character, run) {
                attributes = storage.attributes(at: character, effectiveRange: &run)
            }
            if attributes[.markdownHidden] != nil || attributes[.markdownTableTab] != nil {
                if changedProperties == nil {
                    changedProperties = Array(UnsafeBufferPointer(start: properties, count: glyphRange.length))
                }
                // Null glyphs at the start of a line push the visible text onto
                // a new line fragment; a control character with zero
                // advancement takes no space and keeps the line whole.
                changedProperties?[index] = .controlCharacter
            } else if attributes[.markdownBullet] != nil, let bullet = bulletGlyph(in: font) {
                if changedGlyphs == nil { changedGlyphs = Array(UnsafeBufferPointer(
                    start: glyphs,
                    count: glyphRange.length
                )) }
                changedGlyphs?[index] = bullet
            }
        }
        guard changedProperties != nil || changedGlyphs != nil else { return 0 }
        // Never write through the pointers we were given; hand over copies.
        let finalProperties = changedProperties ?? Array(UnsafeBufferPointer(
            start: properties,
            count: glyphRange.length
        ))
        let finalGlyphs = changedGlyphs ?? Array(UnsafeBufferPointer(start: glyphs, count: glyphRange.length))
        layoutManager.setGlyphs(
            finalGlyphs,
            properties: finalProperties,
            characterIndexes: characterIndexes,
            font: font,
            forGlyphRange: glyphRange
        )
        return glyphRange.length
    }

    /// Whether any character of the run is drawn differently. Source mode
    /// never sets these attributes, so there this is the whole cost: a few
    /// lookups per attribute run instead of three per character.
    private static func hasRichGlyphs(
        _ storage: NSTextStorage,
        characterIndexes: UnsafePointer<Int>,
        count: Int
    ) -> Bool {
        let first = characterIndexes[0]
        let end = min(storage.length, characterIndexes[count - 1] + 1)
        guard first < end else { return false }
        let span = NSRange(location: first, length: end - first)
        for key in [NSAttributedString.Key.markdownHidden, .markdownTableTab, .markdownBullet] {
            var found = false
            storage.enumerateAttribute(key, in: span, options: .longestEffectiveRangeNotRequired) { value, _, stop in
                if value != nil {
                    found = true
                    stop.pointee = true
                }
            }
            if found { return true }
        }
        return false
    }

    private static func bulletGlyph(in font: NSFont) -> CGGlyph? {
        var character: UniChar = 0x2022 // •
        var glyph: CGGlyph = 0
        return CTFontGetGlyphsForCharacters(font, &character, &glyph, 1) ? glyph : nil
    }

    /// Hidden characters take no space; other control characters (tabs,
    /// line breaks) keep their normal behaviour.
    static func controlCharacterAction(
        _ layoutManager: NSLayoutManager,
        proposed action: NSLayoutManager.ControlCharacterAction,
        at characterIndex: Int
    ) -> NSLayoutManager.ControlCharacterAction {
        guard let storage = layoutManager.textStorage, characterIndex < storage.length else { return action }
        if storage.attribute(.markdownTableTab, at: characterIndex, effectiveRange: nil) != nil {
            return .horizontalTab // a table pipe moves to the next column stop
        }
        guard storage.attribute(.markdownHidden, at: characterIndex, effectiveRange: nil) != nil else { return action }
        return .zeroAdvancement
    }
}
