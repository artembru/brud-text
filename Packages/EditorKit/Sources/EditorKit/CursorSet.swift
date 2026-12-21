import Foundation

/// Several cursors, each a range (empty for an insertion point). Kept sorted
/// and merged, so one edit never applies twice at the same place.
struct CursorSet: Equatable {
    private(set) var ranges: [NSRange]

    init(_ ranges: [NSRange]) {
        self.ranges = Self.normalised(ranges)
    }

    var count: Int { ranges.count }

    mutating func add(_ range: NSRange) {
        ranges = Self.normalised(ranges + [range])
    }

    /// The edits for one change at every cursor, in document order, and the
    /// cursors after it.
    struct Plan {
        let ranges: [NSRange]
        let strings: [String]
        let cursors: CursorSet
    }

    /// One edit at every cursor: `replace` gets each cursor and returns the
    /// range to replace and its new text.
    func edits(in text: NSString, _ replace: (NSRange) -> (range: NSRange, text: String)?) -> Plan {
        var editRanges: [NSRange] = [], strings: [String] = [], after: [NSRange] = []
        var shift = 0
        for cursor in ranges {
            guard let edit = replace(cursor),
                  edit.range.location >= (editRanges.last.map(NSMaxRange) ?? 0), // never overlap a previous edit
                  NSMaxRange(edit.range) <= text.length
            else {
                after.append(NSRange(location: cursor.location + shift, length: cursor.length))
                continue
            }
            editRanges.append(edit.range)
            strings.append(edit.text)
            let inserted = (edit.text as NSString).length
            after.append(NSRange(location: edit.range.location + shift + inserted, length: 0))
            shift += inserted - edit.range.length
        }
        return Plan(ranges: editRanges, strings: strings, cursors: CursorSet(after))
    }

    /// Applies edits from `edits(in:_:)` to a string, last first.
    static func apply(_ ranges: [NSRange], _ strings: [String], to text: NSMutableString) {
        for (range, string) in zip(ranges, strings).reversed() {
            text.replaceCharacters(in: range, with: string)
        }
    }

    private static func normalised(_ ranges: [NSRange]) -> [NSRange] {
        let sorted = ranges.sorted { ($0.location, $0.length) < ($1.location, $1.length) }
        var merged: [NSRange] = []
        for range in sorted {
            if let last = merged.last, range.location <= NSMaxRange(last),
               !(last.length == 0 && range.length == 0 && range.location != last.location)
            {
                merged[merged.count - 1] = NSUnionRange(last, range)
            } else {
                merged.append(range)
            }
        }
        return merged
    }
}
