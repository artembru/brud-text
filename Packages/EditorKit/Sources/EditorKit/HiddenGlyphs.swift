import AppKit
import MarkdownKit

/// Draws characters marked `.markdownHidden` as nothing by giving their glyphs
/// the null property (decision 0004 chose TextKit 1 for this). The text and
/// its offsets are untouched.
enum HiddenGlyphs {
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
        guard let storage = layoutManager.textStorage, glyphRange.length > 0 else { return 0 }
        var changed: [NSLayoutManager.GlyphProperty]?
        for index in 0 ..< glyphRange.length {
            let character = characterIndexes[index]
            guard character < storage.length,
                  storage.attribute(.markdownHidden, at: character, effectiveRange: nil) != nil
            else { continue }
            if changed == nil { changed = Array(UnsafeBufferPointer(start: properties, count: glyphRange.length)) }
            changed?[index] = .null
        }
        guard let changed else { return 0 }
        // Never write through the properties pointer; hand over a copy.
        layoutManager.setGlyphs(
            glyphs,
            properties: changed,
            characterIndexes: characterIndexes,
            font: font,
            forGlyphRange: glyphRange
        )
        return glyphRange.length
    }
}
