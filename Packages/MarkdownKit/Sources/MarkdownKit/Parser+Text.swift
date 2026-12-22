import Foundation
import SwiftTreeSitter

public extension Parser {
    /// Parses `text`, reusing `tree` where it still applies. The library's
    /// own string reader copies each chunk through a slow path when the text
    /// comes from a text view, which took most of a keystroke in a long file.
    func parse(tree: MutableTree?, text: String) -> MutableTree? {
        let characters = text as NSString
        let length = characters.length
        return parse(tree: tree) { byteOffset, _ -> Data? in
            let start = byteOffset / MemoryLayout<unichar>.size
            let count = min(ParserText.chunkLength, length - start)
            guard count > 0 else { return nil }
            var chunk = [unichar](repeating: 0, count: count)
            characters.getCharacters(&chunk, range: NSRange(location: start, length: count))
            return chunk.withUnsafeBytes { Data($0) }
        }
    }
}

private enum ParserText {
    /// UTF-16 units handed to the parser at a time.
    static let chunkLength = 2048
}
