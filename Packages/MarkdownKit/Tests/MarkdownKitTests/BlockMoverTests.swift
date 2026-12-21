import Foundation
@testable import MarkdownKit
import Testing

@MainActor
struct BlockMoverTests {
    private func moved(_ text: String, at fragment: String, _ direction: MoveDirection) throws -> String? {
        let tree = try MarkdownSyntaxTree()
        tree.load(text)
        let offset = (text as NSString).range(of: fragment).location
        guard let move = BlockMover.move(blockAt: offset, direction, in: text, blocks: tree.blocks(in: text)) else {
            return nil
        }
        return (text as NSString).replacingCharacters(in: move.range, with: move.replacement)
    }

    @Test func paragraphsSwapAndKeepTheirSpacing() throws {
        let text = "# Title\n\nFirst.\n\nSecond."
        #expect(try moved(text, at: "Second", .up) == "# Title\n\nSecond.\n\nFirst.")
        #expect(try moved(text, at: "First", .down) == "# Title\n\nSecond.\n\nFirst.")
    }

    @Test func listItemsMoveAmongTheirSiblingsWithNestedItems() throws {
        let text = "- one\n- two\n  - two a\n- three\n"
        #expect(try moved(text, at: "three", .up) == "- one\n- three\n- two\n  - two a\n")
        #expect(try moved(text, at: "one", .up) == nil) // already first in its list
    }

    @Test func codeBlocksMoveWhole() throws {
        let text = "Intro.\n\n```\na\n\nb\n```\n\nOutro.\n"
        #expect(try moved(text, at: "Outro", .up) == "Intro.\n\nOutro.\n\n```\na\n\nb\n```\n")
    }

    @Test func movingNeverLosesOrAddsCharacters() throws {
        let text = "A.\n\n> quote\n\n- x\n- y\n\n| a | b |\n| - | - |\n\nZ.\n"
        let result = try #require(try moved(text, at: "quote", .down))
        #expect(result.sorted() == text.sorted())
        #expect(result == "A.\n\n- x\n- y\n\n> quote\n\n| a | b |\n| - | - |\n\nZ.\n") // past the whole list
    }
}
