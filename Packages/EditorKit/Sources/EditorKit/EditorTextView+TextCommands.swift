import AppKit

/// Format ▸ Markdown commands and Edit ▸ Lines commands. Each is one
/// undoable edit, made through the text rules in `TextCommands`.
extension EditorTextView {
    @objc func toggleBold(_: Any?) {
        run { TextCommands.toggleWrap("**", in: $0, selection: $1) }
    }

    @objc func toggleItalic(_: Any?) {
        run { TextCommands.toggleWrap("*", in: $0, selection: $1) }
    }

    @objc func toggleInlineCode(_: Any?) {
        run { TextCommands.toggleWrap("`", in: $0, selection: $1) }
    }

    @objc func insertLink(_: Any?) {
        run { TextCommands.link(in: $0, selection: $1) }
    }

    @objc func toggleTaskItem(_: Any?) {
        run { TextCommands.toggleTask(in: $0, selection: $1) }
    }

    /// The menu item's tag is the level: 1 to 6, or 0 for body text.
    @objc func setHeadingLevel(_ sender: Any?) {
        let level = min(6, max(0, (sender as? NSMenuItem)?.tag ?? 0))
        run { TextCommands.setHeading(level, in: $0, selection: $1) }
    }

    @objc func toggleComment(_: Any?) {
        guard let syntax = language.commentSyntax else { return }
        run { TextCommands.toggleComment(syntax, in: $0, selection: $1) }
    }

    @objc func duplicateLine(_: Any?) {
        run { [lineEnding] in TextCommands.duplicateLines(in: $0, selection: $1, lineEnding: lineEnding) }
    }

    @objc func moveLineUp(_: Any?) {
        run { [lineEnding] in TextCommands.moveLines(up: true, in: $0, selection: $1, lineEnding: lineEnding) }
    }

    @objc func moveLineDown(_: Any?) {
        run { [lineEnding] in TextCommands.moveLines(up: false, in: $0, selection: $1, lineEnding: lineEnding) }
    }

    override func deleteBackward(_ sender: Any?) {
        if closesBrackets, let pair = AutoPair.deleteBackward(in: string as NSString, selection: selectedRange()) {
            return apply(pair)
        }
        super.deleteBackward(sender)
    }

    private func run(_ rule: (NSString, NSRange) -> TextReplacement?) {
        guard isEditable, let replacement = rule(string as NSString, selectedRange()) else { return }
        apply(replacement)
    }

    /// Makes one edit the way typing does, so undo, the session and
    /// highlighting all see it.
    func apply(_ replacement: TextReplacement) {
        guard shouldChangeText(in: replacement.range, replacementString: replacement.text) else { return }
        replaceCharacters(in: replacement.range, with: replacement.text)
        didChangeText()
        setSelectedRange(replacement.selection)
        scrollRangeToVisible(replacement.selection)
    }
}
