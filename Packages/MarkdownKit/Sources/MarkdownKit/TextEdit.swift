/// One edit in UTF-16 offsets, with the row and UTF-16 column of each end,
/// as the parser needs to update its tree.
public struct TextEdit: Sendable, Equatable {
    public struct Position: Sendable, Equatable {
        public let offset: Int
        public let row: Int
        public let column: Int

        public init(offset: Int, row: Int, column: Int) {
            self.offset = offset
            self.row = row
            self.column = column
        }
    }

    public let start: Position
    public let oldEnd: Position
    public let newEnd: Position

    public init(start: Position, oldEnd: Position, newEnd: Position) {
        self.start = start
        self.oldEnd = oldEnd
        self.newEnd = newEnd
    }
}

/// A named range from a syntax query, in UTF-16 offsets.
public struct SyntaxCapture: Sendable, Equatable {
    public let name: String
    public let location: Int
    public let length: Int

    public init(name: String, location: Int, length: Int) {
        self.name = name
        self.location = location
        self.length = length
    }
}
