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
