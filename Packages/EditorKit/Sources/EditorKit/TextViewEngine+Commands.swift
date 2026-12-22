import AppKit
import MarkdownKit

extension TextViewEngine {
    /// Moves the block at `offset` by `positions` among its siblings (a drag
    /// of its handle) as a single undo step.
    func moveBlock(at offset: Int, by positions: Int) {
        guard positions != 0 else { return }
        let undo = textView.undoManager
        undo?.beginUndoGrouping()
        textView.setSelectedRange(NSRange(location: offset, length: 0))
        for _ in 0 ..< abs(positions) {
            moveBlock(positions > 0 ? .down : .up)
        }
        undo?.endUndoGrouping()
    }

    /// Rich mode shows a drag handle in a left margin; source mode has
    /// neither.
    func updateDragHandle() {
        guard mode == .rich, textView.isEditable, let tree = highlighter?.markdownTree else {
            textView.dragHandle = nil
            textView.textContainerInset = EditorLayout.textInset
            return
        }
        let handle = BlockDragHandle(textView: textView)
        handle.blocks = { [weak self] in
            guard let self else { return [] }
            return tree.blocks(in: textView.string)
        }
        handle.move = { [weak self] offset, positions in self?.moveBlock(at: offset, by: positions) }
        handle.color = theme.syntaxMarkerColor
        textView.dragHandle = handle
        updateRichColumn()
    }

    /// Rich mode keeps lines to a readable length: in a wide window the text
    /// column stops growing and sits in the middle, with the drag handle
    /// beside it.
    func updateRichColumn() {
        guard mode == .rich else { return }
        let spare = textView.bounds.width - theme.richMaxLineWidth
        let inset = max(DragHandleLayout.gutter, (spare / 2).rounded())
        guard inset != textView.textContainerInset.width else { return }
        textView.textContainerInset = NSSize(width: inset, height: EditorLayout.textInset.height)
        textView.needsDisplay = true
    }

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

public extension TextViewEngine {
    func exportDocument() throws -> NSAttributedString {
        let text = textView.string
        if highlighter?.markdownTree != nil {
            return try RichExport.document(fromMarkdown: text, theme: theme)
        }
        let document = NSMutableAttributedString(
            string: text,
            attributes: [.font: theme.editorFont, .foregroundColor: theme.textColor]
        )
        let all = NSRange(location: 0, length: document.length)
        for capture in highlighter?.styledCaptures(in: all, text: text) ?? [] {
            guard let color = capture.style.color(in: theme) else { continue }
            document.addAttribute(.foregroundColor, value: color, range: capture.range)
        }
        return RichExport.printable(document)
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
