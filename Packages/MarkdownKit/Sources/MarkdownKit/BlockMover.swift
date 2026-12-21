import Foundation

/// A movable piece of a Markdown document: a top-level block (paragraph,
/// heading, code block, quote, table, divider) or a list item with its nested
/// items. `group` names its siblings: blocks move only among their group.
public struct MarkdownBlock: Sendable, Equatable {
    public let location: Int
    public let length: Int
    public let group: Int

    public init(location: Int, length: Int, group: Int) {
        self.location = location
        self.length = length
        self.group = group
    }

    public var range: NSRange { NSRange(location: location, length: length) }
}

public enum MoveDirection: Sendable {
    case up
    case down
}

/// Swaps a block with its neighbour as one text replacement. Spacing stays
/// where it was: each position keeps its own trailing blank lines, so moving
/// the last block up still leaves one blank line between blocks.
public enum BlockMover {
    public struct Move: Sendable, Equatable {
        /// The text to replace: both blocks.
        public let range: NSRange
        public let replacement: String
        /// Where the moved block starts after the move.
        public let movedBlockLocation: Int
    }

    public static func move(
        blockAt offset: Int,
        _ direction: MoveDirection,
        in text: String,
        blocks: [MarkdownBlock]
    ) -> Move? {
        guard let index = blocks.lastIndex(where: { $0.location <= offset && offset <= NSMaxRange($0.range) })
        else { return nil }
        let block = blocks[index]
        let siblings = blocks.indices.filter { blocks[$0].group == block.group }
        guard let position = siblings.firstIndex(of: index) else { return nil }
        let neighbourPosition = direction == .up ? position - 1 : position + 1
        guard siblings.indices.contains(neighbourPosition) else { return nil }
        let neighbour = blocks[siblings[neighbourPosition]]
        let (first, second) = direction == .up ? (neighbour, block) : (block, neighbour)

        let nsText = text as NSString
        let firstParts = split(nsText.substring(with: first.range))
        let secondParts = split(nsText.substring(with: second.range))
        let replacement = secondParts.content + firstParts.separator + firstParts.content + secondParts.separator
        let range = NSRange(location: first.location, length: NSMaxRange(second.range) - first.location)
        let movedLocation = direction == .up
            ? first.location
            : first.location + (secondParts.content + firstParts.separator as NSString).length
        return Move(range: range, replacement: replacement, movedBlockLocation: movedLocation)
    }

    /// A block's text without, and with only, its trailing line breaks.
    private static func split(_ blockText: String) -> (content: String, separator: String) {
        let content = blockText.replacingOccurrences(of: #"[\r\n]+$"#, with: "", options: .regularExpression)
        return (content, String(blockText.dropFirst(content.count)))
    }
}
