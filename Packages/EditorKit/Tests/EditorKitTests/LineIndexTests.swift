@testable import EditorKit
import Foundation
import Testing

struct LineIndexTests {
    @Test(arguments: [
        ("", [0]),
        ("one", [0]),
        ("one\ntwo", [0, 4]),
        ("one\n", [0, 4]),
        ("a\r\nb\r\n", [0, 3, 6]),
        ("a\rb\r", [0, 2, 4]),
        ("\n\n", [0, 1, 2]),
    ])
    func buildsLineStarts(text: String, expected: [Int]) {
        #expect(LineIndex(text: text as NSString).lineStarts == expected)
    }

    @Test func findsTheLineOfAnOffset() {
        let index = LineIndex(text: "ab\ncd\n\nef")
        #expect(index.line(containing: 0) == 0)
        #expect(index.line(containing: 2) == 0)
        #expect(index.line(containing: 3) == 1)
        #expect(index.line(containing: 6) == 2)
        #expect(index.line(containing: 9) == 3)
        #expect(index.isLineStart(7))
        #expect(!index.isLineStart(8))
    }

    @Test func joiningAndSplittingCRLFUpdatesCorrectly() {
        let text = NSMutableString(string: "a\r")
        var index = LineIndex(text: text)
        text.append("\nb") // "\r" + "\n" now one break
        index.update(editedRange: NSRange(location: 2, length: 2), changeInLength: 2, in: text)
        #expect(index.lineStarts == LineIndex(text: text).lineStarts)

        text.insert("x", at: 2) // splits "\r\n" into "\r" and "\n"
        index.update(editedRange: NSRange(location: 2, length: 1), changeInLength: 1, in: text)
        #expect(index.lineStarts == LineIndex(text: text).lineStarts)
    }

    /// Random edits must leave the index equal to a full rebuild.
    @Test func randomEditsMatchAFullRebuild() {
        var generator = SeededGenerator(seed: 42)
        let pieces = ["a", "bc", "\n", "\r\n", "\r", "xy\nz", "", "\n\n"]
        let text = NSMutableString(string: "start\nof\r\nthe text\r")
        var index = LineIndex(text: text)
        for _ in 0 ..< 2000 {
            let location = Int.random(in: 0 ... text.length, using: &generator)
            let length = Int.random(in: 0 ... min(4, text.length - location), using: &generator)
            let replacement = pieces.randomElement(using: &generator) ?? ""
            text.replaceCharacters(in: NSRange(location: location, length: length), with: replacement)
            let newLength = (replacement as NSString).length
            index.update(
                editedRange: NSRange(location: location, length: newLength),
                changeInLength: newLength - length,
                in: text
            )
            #expect(index.lineStarts == LineIndex(text: text).lineStarts)
        }
    }
}

/// Deterministic random numbers so a failure can be reproduced.
private struct SeededGenerator: RandomNumberGenerator {
    private var state: UInt64
    init(seed: UInt64) { state = seed }
    mutating func next() -> UInt64 {
        state = state &* 6_364_136_223_846_793_005 &+ 1_442_695_040_888_963_407
        return state
    }
}
