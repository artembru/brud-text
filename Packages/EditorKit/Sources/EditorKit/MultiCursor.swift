import AppKit

/// Editing at several places at once. The text view's own selection is the
/// primary cursor; the others are drawn here. Any selection change this
/// class did not make (a plain click, an unhandled key) returns to one cursor.
@MainActor
final class MultiCursor {
    private weak var textView: NSTextView?
    private(set) var cursors: CursorSet?
    private var isSyncing = false

    init(textView: NSTextView) {
        self.textView = textView
    }

    var isActive: Bool { (cursors?.count ?? 0) > 1 }

    func clear() {
        guard cursors != nil else { return }
        cursors = nil
        textView?.needsDisplay = true
    }

    /// Called on every selection change; ends multi-cursor editing when the
    /// change came from elsewhere.
    func selectionChanged() {
        if !isSyncing { clear() }
    }

    func add(_ range: NSRange) {
        guard let textView else { return }
        var set = cursors ?? CursorSet([textView.selectedRange()])
        set.add(range)
        update(set, primary: range)
    }

    // MARK: Editing

    /// Applies one edit at every cursor as a single undoable change.
    func edit(_ replace: (NSRange) -> (range: NSRange, text: String)?) {
        guard let textView, let storage = textView.textStorage, let cursors else { return }
        let plan = cursors.edits(in: storage.string as NSString, replace)
        guard !plan.ranges.isEmpty,
              textView.shouldChangeText(inRanges: plan.ranges.map(NSValue.init), replacementStrings: plan.strings)
        else { return }
        storage.beginEditing()
        for (range, string) in zip(plan.ranges, plan.strings).reversed() {
            storage.replaceCharacters(in: range, with: string)
        }
        storage.endEditing()
        textView.didChangeText()
        update(plan.cursors, primary: plan.cursors.ranges.last)
    }

    func insert(_ string: String) {
        edit { (range: $0, text: string) }
    }

    func deleteBackward() {
        guard let text = textView?.string as NSString? else { return }
        edit { cursor in
            if cursor.length > 0 { return (cursor, "") }
            guard cursor.location > 0 else { return nil }
            return (text.rangeOfComposedCharacterSequence(at: cursor.location - 1), "")
        }
    }

    func deleteForward() {
        guard let text = textView?.string as NSString? else { return }
        edit { cursor in
            if cursor.length > 0 { return (cursor, "") }
            guard cursor.location < text.length else { return nil }
            return (text.rangeOfComposedCharacterSequence(at: cursor.location), "")
        }
    }

    // MARK: Movement

    /// Moves every cursor for the standard movement commands; returns false
    /// for commands it does not handle.
    func move(_ selector: Selector) -> Bool {
        guard let textView, let cursors else { return false }
        let text = textView.string as NSString
        let transform: (NSRange) -> NSRange
        switch selector {
        case #selector(NSResponder.moveLeft(_:)):
            transform = { $0.length > 0 ? NSRange(location: $0.location, length: 0)
                : NSRange(location: max(0, $0.location - 1), length: 0)
            }
        case #selector(NSResponder.moveRight(_:)):
            transform = { $0.length > 0 ? NSRange(location: NSMaxRange($0), length: 0)
                : NSRange(location: min(text.length, $0.location + 1), length: 0)
            }
        case #selector(NSResponder.moveUp(_:)):
            transform = {
                NSRange(location: self.verticalNeighbour(of: $0.location, up: true) ?? $0.location, length: 0)
            }
        case #selector(NSResponder.moveDown(_:)):
            transform = {
                NSRange(location: self.verticalNeighbour(of: $0.location, up: false) ?? $0.location, length: 0)
            }
        case #selector(NSResponder.moveToBeginningOfLine(_:)), #selector(NSResponder.moveToLeftEndOfLine(_:)):
            transform = { NSRange(
                location: text.lineRange(for: NSRange(location: $0.location, length: 0)).location,
                length: 0
            ) }
        case #selector(NSResponder.moveToEndOfLine(_:)), #selector(NSResponder.moveToRightEndOfLine(_:)):
            transform = { NSRange(location: Self.lineContentEnd(at: $0.location, in: text), length: 0) }
        default:
            return false
        }
        let moved = CursorSet(cursors.ranges.map(transform))
        update(moved, primary: moved.ranges.last)
        return true
    }

    // MARK: Commands

    /// Ctrl-Shift-Up/Down: a new cursor on the line above or below the
    /// first or last cursor, at the same horizontal position.
    func addCursor(up: Bool) {
        guard let textView else { return }
        let ranges = cursors?.ranges ?? [textView.selectedRange()]
        guard let from = up ? ranges.first : ranges.last,
              let target = verticalNeighbour(of: from.location, up: up), target != from.location
        else { return NSSound.beep() }
        add(NSRange(location: target, length: 0))
    }

    /// Cmd-D: selects the word at the caret, then adds the next occurrence
    /// of the selected text each time.
    func addNextOccurrence() {
        guard let textView else { return }
        let text = textView.string as NSString
        let last = cursors?.ranges.last ?? textView.selectedRange()
        guard last.length > 0 else {
            textView.setSelectedRange(textView.selectionRange(forProposedRange: last, granularity: .selectByWord))
            return
        }
        let needle = text.substring(with: last)
        var found = text.range(
            of: needle,
            range: NSRange(location: NSMaxRange(last), length: text.length - NSMaxRange(last))
        )
        if found.location == NSNotFound { found = text.range(of: needle) } // wrap to the top
        guard found.location != NSNotFound, cursors?.ranges.contains(found) != true, found != last else {
            return NSSound.beep()
        }
        add(found)
    }

    /// Ctrl-Cmd-G: a selection at every occurrence of the selected text.
    func selectAllOccurrences() {
        guard let textView else { return }
        let text = textView.string as NSString
        let selection = textView.selectedRange()
        guard selection.length > 0 else { return NSSound.beep() }
        let needle = text.substring(with: selection)
        var found: [NSRange] = []
        var searchStart = 0
        while searchStart < text.length {
            let range = text.range(of: needle, range: NSRange(location: searchStart, length: text.length - searchStart))
            guard range.location != NSNotFound else { break }
            found.append(range)
            searchStart = NSMaxRange(range)
        }
        update(CursorSet(found), primary: selection)
    }

    /// Shift-Cmd-L: a cursor at the end of every line of the selection.
    func splitSelectionIntoLines() {
        guard let textView else { return }
        let text = textView.string as NSString
        let selection = textView.selectedRange()
        guard selection.length > 0 else { return NSSound.beep() }
        var ends: [NSRange] = []
        text.enumerateSubstrings(in: selection, options: [.byLines, .substringNotRequired]) { _, line, _, _ in
            ends.append(NSRange(location: NSMaxRange(line), length: 0))
        }
        update(CursorSet(ends), primary: ends.last)
    }

    // MARK: Drawing

    /// Draws every cursor except the primary, which the text view draws.
    func draw(in dirtyRect: NSRect, insertionColor: NSColor, selectionColor: NSColor) {
        guard let textView, let cursors, cursors.count > 1,
              let layoutManager = textView.layoutManager, let container = textView.textContainer
        else { return }
        let primary = textView.selectedRange()
        for cursor in cursors.ranges where cursor != primary {
            if cursor.length > 0 {
                let glyphs = layoutManager.glyphRange(forCharacterRange: cursor, actualCharacterRange: nil)
                selectionColor.setFill()
                layoutManager.enumerateEnclosingRects(
                    forGlyphRange: glyphs,
                    withinSelectedGlyphRange: glyphs,
                    in: container
                ) { rect, _ in
                    rect.offsetBy(dx: textView.textContainerOrigin.x, dy: textView.textContainerOrigin.y)
                        .fill(using: .plusDarker)
                }
            } else {
                var caret = caretRect(at: cursor.location)
                guard caret.intersects(dirtyRect) else { continue }
                caret.size.width = 1.5
                insertionColor.setFill()
                caret.fill()
            }
        }
    }

    // MARK: Helpers

    private func update(_ set: CursorSet, primary: NSRange?) {
        guard let textView else { return }
        cursors = set.count > 1 ? set : nil
        isSyncing = true
        textView.setSelectedRange(primary ?? set.ranges.last ?? textView.selectedRange())
        isSyncing = false
        textView.needsDisplay = true
    }

    private func caretRect(at location: Int) -> NSRect {
        guard let textView, let layoutManager = textView.layoutManager, let container = textView.textContainer
        else { return .zero }
        let text = textView.string as NSString
        if location >= text.length, !layoutManager.extraLineFragmentRect.isEmpty {
            return layoutManager.extraLineFragmentRect.offsetBy(
                dx: textView.textContainerOrigin.x,
                dy: textView.textContainerOrigin.y
            )
        }
        let glyph = layoutManager.glyphIndexForCharacter(at: min(location, max(0, text.length - 1)))
        var rect = layoutManager.boundingRect(forGlyphRange: NSRange(location: glyph, length: 1), in: container)
        if location >= text.length { rect.origin.x = rect.maxX }
        let line = layoutManager.lineFragmentRect(forGlyphAt: glyph, effectiveRange: nil)
        return NSRect(
            x: rect.minX + textView.textContainerOrigin.x,
            y: line.minY + textView.textContainerOrigin.y,
            width: 1,
            height: line.height
        )
    }

    /// The character index one line above or below `location`, at the same x.
    private func verticalNeighbour(of location: Int, up: Bool) -> Int? {
        guard let textView else { return nil }
        let caret = caretRect(at: location)
        let target = NSPoint(x: caret.minX + 0.5, y: up ? caret.minY - 2 : caret.maxY + 2)
        guard target.y >= 0, target.y <= textView.bounds.height else { return nil }
        return textView.characterIndexForInsertion(at: target)
    }

    private static func lineContentEnd(at location: Int, in text: NSString) -> Int {
        var end = 0, contentsEnd = 0
        text.getLineStart(nil, end: &end, contentsEnd: &contentsEnd, for: NSRange(location: location, length: 0))
        return contentsEnd
    }
}
