import AppKit
@testable import EditorKit
import Testing
import ThemeKit

/// Applies a replacement to text, returning the new text and selection.
private func applying(_ replacement: TextReplacement?, to text: String) -> (String, NSRange)? {
    guard let replacement else { return nil }
    let result = (text as NSString).replacingCharacters(in: replacement.range, with: replacement.text)
    return (result, replacement.selection)
}

private func range(of part: String, in text: String) -> NSRange {
    (text as NSString).range(of: part)
}

struct TextCommandsTests {
    @Test func boldWrapsAndUnwraps() throws {
        let text = "make this bold"
        let (wrapped, selection) = try #require(applying(
            TextCommands.toggleWrap("**", in: text as NSString, selection: range(of: "bold", in: text)),
            to: text
        ))
        #expect(wrapped == "make this **bold**")
        #expect((wrapped as NSString).substring(with: selection) == "bold")
        let (back, _) = try #require(applying(
            TextCommands.toggleWrap("**", in: wrapped as NSString, selection: selection),
            to: wrapped
        ))
        #expect(back == text)
    }

    @Test func emptySelectionInsertsAPairOfMarkers() throws {
        let (result, selection) = try #require(applying(
            TextCommands.toggleWrap("`", in: "a  b", selection: NSRange(location: 2, length: 0)),
            to: "a  b"
        ))
        #expect(result == "a `` b")
        #expect(selection == NSRange(location: 3, length: 0))
    }

    @Test func linkSelectsWhatIsLeftToFillIn() throws {
        let text = "see docs"
        let (result, selection) = try #require(applying(
            TextCommands.link(in: text as NSString, selection: range(of: "docs", in: text)),
            to: text
        ))
        #expect(result == "see [docs](url)")
        #expect((result as NSString).substring(with: selection) == "url")
    }

    @Test func taskTogglesThroughItsStates() throws {
        var text = "  - buy milk\n"
        for expected in ["  - [ ] buy milk\n", "  - [x] buy milk\n", "  - [ ] buy milk\n"] {
            text = try #require(applying(
                TextCommands.toggleTask(in: text as NSString, selection: NSRange(location: 5, length: 0)),
                to: text
            )).0
            #expect(text == expected)
        }
        #expect(applying(TextCommands.toggleTask(in: "plain", selection: NSRange(location: 0, length: 0)), to: "plain")?
            .0 == "- [ ] plain")
    }

    @Test func headingsReplaceTheLevelAndKeepLineBreaks() {
        let text = "## Title\r\nbody\r\n"
        let all = NSRange(location: 0, length: (text as NSString).length)
        #expect(applying(TextCommands.setHeading(1, in: text as NSString, selection: all), to: text)?
            .0 == "# Title\r\n# body\r\n")
        #expect(applying(TextCommands.setHeading(0, in: text as NSString, selection: all), to: text)?
            .0 == "Title\r\nbody\r\n")
    }

    @Test func commentsGoInAtTheCommonIndentAndComeBackOut() throws {
        let text = "def f():\n    return 1\n\n"
        let all = NSRange(location: 0, length: (text as NSString).length)
        let hash = CommentSyntax(prefix: "#")
        let commented = try #require(applying(
            TextCommands.toggleComment(hash, in: text as NSString, selection: all),
            to: text
        )).0
        #expect(commented == "# def f():\n#     return 1\n\n")
        let restored = applying(
            TextCommands.toggleComment(hash, in: commented as NSString, selection: NSRange(
                location: 0,
                length: (commented as NSString).length
            )),
            to: commented
        )?.0
        #expect(restored == text)
        let html = CommentSyntax(prefix: "<!--", suffix: "-->")
        #expect(applying(
            TextCommands.toggleComment(html, in: "note", selection: NSRange(location: 0, length: 0)),
            to: "note"
        )?.0 == "<!-- note -->")
    }

    @Test func duplicateAddsABreakWhenTheLastLineHasNone() throws {
        let (result, selection) = try #require(applying(
            TextCommands.duplicateLines(in: "a\nb", selection: NSRange(location: 3, length: 0), lineEnding: "\n"),
            to: "a\nb"
        ))
        #expect(result == "a\nb\nb")
        #expect(selection == NSRange(location: 5, length: 0))
        #expect(applying(
            TextCommands.duplicateLines(in: "a\nb\n", selection: NSRange(location: 0, length: 0), lineEnding: "\n"),
            to: "a\nb\n"
        )?.0 == "a\na\nb\n")
    }

    @Test func movingLinesKeepsTheCaretOnTheMovedLine() throws {
        let text = "one\ntwo\nthree"
        let (down, caret) = try #require(applying(
            TextCommands
                .moveLines(
                    up: false,
                    in: text as NSString,
                    selection: NSRange(location: 5, length: 0),
                    lineEnding: "\n"
                ),
            to: text
        ))
        #expect(down == "one\nthree\ntwo")
        #expect((down as NSString).substring(with: (down as NSString).lineRange(for: caret)) == "two")
        let (up, _) = try #require(applying(
            TextCommands.moveLines(up: true, in: down as NSString, selection: caret, lineEnding: "\n"),
            to: down
        ))
        #expect(up == text)
        #expect(TextCommands.moveLines(
            up: true,
            in: text as NSString,
            selection: NSRange(location: 0, length: 0),
            lineEnding: "\n"
        ) == nil)
    }
}

struct AutoPairTests {
    @Test func bracketsCloseAndTheCloserIsSteppedOver() throws {
        let (opened, caret) = try #require(applying(
            AutoPair.insert("(", in: "f", selection: NSRange(location: 1, length: 0)),
            to: "f"
        ))
        #expect(opened == "f()")
        #expect(caret == NSRange(location: 2, length: 0))
        let step = try #require(AutoPair.insert(")", in: opened as NSString, selection: caret))
        #expect(step.text.isEmpty && step.selection == NSRange(location: 3, length: 0))
    }

    @Test func noPairInsideWordsOrAfterLetters() {
        #expect(AutoPair.insert("(", in: "fab", selection: NSRange(location: 1, length: 0)) == nil)
        #expect(AutoPair.insert("'", in: "don", selection: NSRange(location: 3, length: 0)) == nil)
    }

    @Test func aSelectionIsWrapped() {
        #expect(applying(AutoPair.insert("\"", in: "say hi", selection: NSRange(location: 4, length: 2)), to: "say hi")?
            .0 == "say \"hi\"")
    }

    @Test func backspaceRemovesAnEmptyPair() {
        #expect(applying(AutoPair.deleteBackward(in: "x[]", selection: NSRange(location: 2, length: 0)), to: "x[]")?
            .0 == "x")
        #expect(AutoPair.deleteBackward(in: "x[a]", selection: NSRange(location: 2, length: 0)) == nil)
    }
}

@MainActor
struct EditorCommandsInTheViewTests {
    @Test func commandsAreOneUndoableEdit() {
        let engine = TextViewEngine(theme: .standard())
        let window = NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: 400, height: 300),
            styleMask: [.titled],
            backing: .buffered,
            defer: false
        )
        window.contentView = engine.view
        engine.text = "word"
        engine.language = .markdown
        engine.selectedRange = NSRange(location: 0, length: 4)
        engine.textView.toggleBold(nil)
        #expect(engine.text == "**word**")
        engine.textView.undoManager?.undo()
        #expect(engine.text == "word")
    }

    @Test func goToLinePutsTheCaretOnThatLine() {
        let engine = TextViewEngine(theme: .standard())
        engine.text = "a\nb\nc\n"
        engine.goToLine(3)
        #expect(engine.selectedRange == NSRange(location: 4, length: 0))
        engine.goToLine(99)
        #expect(engine.lineAndColumn(at: engine.selectedRange.location).line == engine.lineCount)
    }
}
