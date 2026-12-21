import AppKit
import MarkdownKit

extension TextViewEngine: NSTextViewDelegate {
    public func textDidChange(_: Notification) {
        onTextChange?()
    }
}

extension TextViewEngine: NSTextStorageDelegate {
    public nonisolated func textStorage(
        _: NSTextStorage,
        didProcessEditing editedMask: NSTextStorageEditActions,
        range editedRange: NSRange,
        changeInLength delta: Int
    ) {
        guard editedMask.contains(.editedCharacters) else { return }
        // Text storage edits come from the text view, on the main thread.
        MainActor.assumeIsolated {
            textStorageDidEdit(range: editedRange, changeInLength: delta)
        }
    }
}

extension TextViewEngine: NSLayoutManagerDelegate {
    /// Layout runs on the main thread; the helper only reads the storage.
    public nonisolated func layoutManager( // swiftlint:disable:this function_parameter_count
        _ layoutManager: NSLayoutManager,
        shouldGenerateGlyphs glyphs: UnsafePointer<CGGlyph>,
        properties: UnsafePointer<NSLayoutManager.GlyphProperty>,
        characterIndexes: UnsafePointer<Int>,
        font: NSFont,
        forGlyphRange glyphRange: NSRange
    ) -> Int {
        HiddenGlyphs.generate(
            layoutManager,
            glyphs: glyphs,
            properties: properties,
            characterIndexes: characterIndexes,
            font: font,
            glyphRange: glyphRange
        )
    }

    public nonisolated func layoutManager(
        _ layoutManager: NSLayoutManager,
        shouldUse action: NSLayoutManager.ControlCharacterAction,
        forControlCharacterAt charIndex: Int
    ) -> NSLayoutManager.ControlCharacterAction {
        HiddenGlyphs.controlCharacterAction(layoutManager, proposed: action, at: charIndex)
    }
}
