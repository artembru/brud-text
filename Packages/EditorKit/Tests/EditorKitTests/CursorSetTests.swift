@testable import EditorKit
import Foundation
import Testing

struct CursorSetTests {
    @Test func cursorsStaySortedAndMerged() {
        var cursors = CursorSet([NSRange(location: 5, length: 0), NSRange(location: 1, length: 0)])
        cursors.add(NSRange(location: 5, length: 0))
        cursors.add(NSRange(location: 2, length: 4)) // overlaps 5
        #expect(cursors.ranges == [NSRange(location: 1, length: 0), NSRange(location: 2, length: 4)])
    }

    @Test func typingAtEveryCursorShiftsLaterOnes() {
        let text = NSMutableString(string: "a\nb\nc")
        let cursors = CursorSet([0, 2, 4].map { NSRange(location: $0, length: 0) })
        let edit = cursors.edits(in: text) { (range: $0, text: "- ") }
        CursorSet.apply(edit.ranges, edit.strings, to: text)
        #expect(text as String == "- a\n- b\n- c")
        #expect(edit.cursors.ranges.map(\.location) == [2, 6, 10])
    }

    @Test func deletingBackwardAtEveryCursor() {
        let text = NSMutableString(string: "ab\ncd\nef")
        let cursors = CursorSet([2, 5, 8].map { NSRange(location: $0, length: 0) })
        let edit = cursors.edits(in: text) { cursor in
            cursor.location > 0 ? (NSRange(location: cursor.location - 1, length: 1), "") : nil
        }
        CursorSet.apply(edit.ranges, edit.strings, to: text)
        #expect(text as String == "a\nc\ne")
        #expect(edit.cursors.ranges.map(\.location) == [1, 3, 5])
    }

    @Test func selectionsAreReplaced() {
        let text = NSMutableString(string: "cat dog cat")
        let cursors = CursorSet([NSRange(location: 0, length: 3), NSRange(location: 8, length: 3)])
        let edit = cursors.edits(in: text) { (range: $0, text: "bird") }
        CursorSet.apply(edit.ranges, edit.strings, to: text)
        #expect(text as String == "bird dog bird")
    }
}
