@testable import EditorKit
import Testing

struct IndentationTests {
    @Test func leadingWhitespaceStopsAtText() {
        #expect(Indentation.leadingWhitespace(of: "\t  - item") == "\t  ")
        #expect(Indentation.leadingWhitespace(of: "text") == "")
    }

    @Test func shiftRightKeepsLineBreaks() {
        #expect(Indentation.shiftRight("a\r\nb\n", unit: "\t") == "\ta\r\n\tb\n")
        #expect(Indentation.shiftRight("a\n\nb", unit: "  ") == "  a\n\n  b")
    }

    @Test func shiftLeftRemovesOneLevel() {
        #expect(Indentation.shiftLeft("\t\ta\n      b\n  c\nd") == "\ta\n  b\nc\nd")
    }

    @Test func shiftLeftThenRightRoundTripsTabs() {
        let text = "\tone\r\n\ttwo"
        #expect(Indentation.shiftRight(Indentation.shiftLeft(text), unit: "\t") == text)
    }
}
