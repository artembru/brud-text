import AppKit
import MarkdownKit

extension TextViewEngine {
    /// Swaps the block at the caret with its neighbour as one undoable edit,
    /// keeping the caret at the same place inside the moved block.
    func moveBlock(_ direction: MoveDirection) {
        guard let tree = highlighter?.markdownTree else { return }
        let text = textView.string
        let caret = textView.selectedRange().location
        let blocks = tree.blocks(in: text)
        guard let move = BlockMover.move(blockAt: caret, direction, in: text, blocks: blocks),
              let block = blocks.last(where: { $0.location <= caret && caret <= NSMaxRange($0.range) }),
              textView.shouldChangeText(in: move.range, replacementString: move.replacement)
        else { return NSSound.beep() }
        textView.replaceCharacters(in: move.range, with: move.replacement)
        textView.didChangeText()
        let caretInBlock = caret - block.location
        textView.setSelectedRange(NSRange(location: move.movedBlockLocation + caretInBlock, length: 0))
        textView.scrollRangeToVisible(textView.selectedRange())
    }
}

/// Hooks for tests, which run without a visible window.
extension TextViewEngine {
    var isHighlighting: Bool { highlighter != nil }

    /// Tests run without a visible window, so they can style everything.
    func highlightVisibleTextForTesting(wholeDocument: Bool) {
        let all = NSRange(location: 0, length: (textView.string as NSString).length)
        guard wholeDocument, let highlighter else { return highlightVisibleText() }
        switch mode {
        case .source: highlighter.highlight(all, in: textView.string)
        case .rich:
            guard let markdown = highlighter.markdownTree else { return }
            richMode.style(all, tree: markdown, theme: theme)
        }
    }

    func styledCapturesForTesting() -> [String] {
        let all = NSRange(location: 0, length: (textView.string as NSString).length)
        return (highlighter?.styledCaptures(in: all, text: textView.string) ?? [])
            .map { "\($0.range.location)+\($0.range.length):\($0.style)" }
            .sorted()
    }
}
