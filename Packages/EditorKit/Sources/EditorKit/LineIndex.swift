import Foundation

/// Start offsets (UTF-16) of every line, kept up to date edit by edit so the
/// gutter never counts newlines from the top of a large file.
/// A line ends at "\n", "\r\n" or a lone "\r"; a trailing line break starts a
/// final empty line.
struct LineIndex {
    private(set) var lineStarts: [Int] = [0]

    init(text: NSString) {
        lineStarts = [0] + Self.lineStarts(in: text, from: 1, through: text.length)
    }

    var lineCount: Int { lineStarts.count }

    /// Zero-based line containing `offset`.
    func line(containing offset: Int) -> Int {
        var low = 0, high = lineStarts.count - 1
        while low < high {
            let middle = (low + high + 1) / 2
            if lineStarts[middle] <= offset { low = middle } else { high = middle - 1 }
        }
        return low
    }

    func isLineStart(_ offset: Int) -> Bool {
        lineStarts[line(containing: offset)] == offset
    }

    /// Updates the index after `editedRange` (in the new text) replaced text
    /// whose length differed by `changeInLength`.
    mutating func update(editedRange: NSRange, changeInLength: Int, in text: NSString) {
        // Whether `p` starts a line depends on the characters at p - 1 and p,
        // so starts in [location, editEnd + 1] can change; later ones only move.
        let location = editedRange.location
        let oldEnd = editedRange.upperBound - changeInLength
        let firstAffected = max(1, location)
        let oldLastAffected = oldEnd + 1

        let removeFrom = lowerBound(firstAffected)
        let removeTo = lowerBound(oldLastAffected + 1)
        let shifted = lineStarts[removeTo...].map { $0 + changeInLength }
        let rescanned = Self.lineStarts(
            in: text,
            from: firstAffected,
            through: min(editedRange.upperBound + 1, text.length)
        )
        lineStarts.replaceSubrange(removeFrom..., with: rescanned + shifted)
    }

    /// Index of the first line start that is >= `offset`.
    private func lowerBound(_ offset: Int) -> Int {
        var low = 0, high = lineStarts.count
        while low < high {
            let middle = (low + high) / 2
            if lineStarts[middle] < offset { low = middle + 1 } else { high = middle }
        }
        return low
    }

    /// Line starts at positions in `from...through` (each position p is a
    /// start when the character before it ends a line).
    private static func lineStarts(in text: NSString, from start: Int, through end: Int) -> [Int] {
        guard start <= end, start >= 1 else { return [] }
        let newline: unichar = 0x0A, carriageReturn: unichar = 0x0D
        let readEnd = min(end + 1, text.length) // one past, to see "\r\n"
        let readStart = start - 1
        var buffer = [unichar](repeating: 0, count: readEnd - readStart)
        text.getCharacters(&buffer, range: NSRange(location: readStart, length: readEnd - readStart))
        var starts: [Int] = []
        for position in start ... end {
            let previous = buffer[position - 1 - readStart]
            let isStart: Bool
            if previous == newline {
                isStart = true
            } else if previous == carriageReturn {
                let next = position < readEnd ? buffer[position - readStart] : 0
                isStart = next != newline
            } else {
                isStart = false
            }
            if isStart { starts.append(position) }
        }
        return starts
    }
}
