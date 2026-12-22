import AppKit
@testable import EditorKit
import MarkdownKit
import Testing
import ThemeKit

@MainActor
struct LatexHighlightingTests {
    /// The captures of `text` as "name|characters" in order.
    private func tokens(_ text: String) -> [String] {
        let tree = LatexSyntaxTree()
        tree.load(text)
        let whole = NSRange(location: 0, length: (text as NSString).length)
        return tree.highlightCaptures(in: whole, text: text).map {
            let range = NSRange(location: $0.location, length: $0.length)
            return "\($0.name)|\((text as NSString).substring(with: range))"
        }
    }

    private func math(_ text: String) -> [String] {
        tokens(text).filter { $0.hasPrefix("string|") }.map { String($0.dropFirst("string|".count)) }
    }

    @Test func commentsRunToTheEndOfTheLineUnlessEscaped() {
        #expect(tokens("50\\% off % note $x$\r\nnext") == ["string.escape|\\%", "comment|% note $x$"])
        #expect(tokens("a\\\\% note") == ["string.escape|\\\\", "comment|% note"])
    }

    @Test func commandsBracketsAndSeparators() {
        #expect(tokens("\\section*{One} a & b") == [
            "tag|\\section*", "punctuation.bracket|{", "punctuation.bracket|}", "operator|&",
        ])
        #expect(tokens("\\my@cmd[x]") == ["tag|\\my@cmd", "punctuation.bracket|[", "punctuation.bracket|]"])
        #expect(tokens("end \\") == ["tag|\\"])
        #expect(tokens("\\🙂x") == ["string.escape|\\🙂"])
    }

    @Test(arguments: [
        ("a $x+1$ b", ["x+1"]),
        ("a $$x\ny$$ b", ["x\n", "y"]),
        ("a \\(x\\) b", ["x"]),
        ("a \\[x\\] b", ["x"]),
        ("\\begin{align*}x\\end{align*} b", ["x"]),
        ("$x% $ still math\ny$ b", ["x", "\n", "y"]),
        ("costs \\$5 and \\$6", []),
        ("line \\\\[2pt] next", []),
        ("$a \\$ b$ c", ["a ", " b"]),
        ("\\[x \\text{if $y$}\\] c", ["x ", "if ", "y"]),
        ("\\begin{itemize} x \\end{itemize}", []),
    ])
    func mathIsSetApart(text: String, expected: [String]) {
        #expect(math(text) == expected)
    }

    @Test(arguments: ["$", "$$", "\\(", "\\[", "\\begin{equation}"])
    func unclosedMathEndsAtABlankLine(opener: String) {
        #expect(math("a \(opener)x\n \t\nplain % note\n") == ["x\n"])
        #expect(tokens("a \(opener)x\n\nplain % note\n").last == "comment|% note")
    }

    @Test(arguments: ["verbatim", "lstlisting"])
    func verbatimTextIsLiteral(environment: String) {
        let text = "\\begin{\(environment)}\n100% $x \\y\n\n\\end{other}\n\\end{\(environment)} $z$"
        #expect(tokens(text).filter { $0.hasPrefix("text.literal|") } == [
            "text.literal|\n", "text.literal|100% $x \\y\n", "text.literal|\n", "text.literal|\\end{other}\n",
        ])
        #expect(!tokens(text).contains { $0.hasPrefix("comment") })
        #expect(math(text) == ["z"])
    }

    @Test func unclosedVerbatimRunsToTheEnd() {
        #expect(tokens("\\begin{verbatim}\n\n% a\n$b").suffix(2) == ["text.literal|% a\n", "text.literal|$b"])
    }

    @Test func inlineVerbatimIsLiteral() {
        #expect(tokens("\\verb|%$| x") == [
            "tag|\\verb", "punctuation.delimiter||", "text.literal|%$", "punctuation.delimiter||",
        ])
        #expect(tokens("\\verb*+a+").contains("text.literal|a"))
        #expect(tokens("\\lstinline[language=C]{a%b}").contains("text.literal|a%b"))
        #expect(tokens("\\verb|open\n% note").last == "comment|% note")
    }

    /// After many edits the kept states must give what a fresh scan gives.
    @Test(arguments: [3, 11, 29])
    func incrementalScanMatchesAFreshScan(seed: UInt64) {
        let engine = TextViewEngine(theme: .standard())
        engine.text = "\\section{A}\n\nText $x$ % note\n\n\\begin{verbatim}\n%\n\\end{verbatim}\r\n\\[ y \\]\n"
        engine.language = .latex
        var generator = SeededGenerator(seed: seed)
        let pieces = [
            "$", "$$", "%", "\\", "\n", "\r", "\r\n", "\n\n", "x", " ", "{", "}", "\\[", "\\]", "\\(", "\\)", "",
            "\\begin{verbatim}", "\\end{verbatim}", "\\begin{align}", "\\end{align}", "\\verb|",
        ]
        for step in 0 ..< 600 {
            let length = (engine.text as NSString).length
            let location = Int.random(in: 0 ... length, using: &generator)
            let removal = Int.random(in: 0 ... min(6, length - location), using: &generator)
            engine.textView.insertText(
                pieces.randomElement(using: &generator) ?? "",
                replacementRange: NSRange(location: location, length: removal)
            )
            guard step.isMultiple(of: 10) else { continue }
            let fresh = TextViewEngine(theme: .standard())
            fresh.text = engine.text
            fresh.language = .latex
            #expect(engine.styledCapturesForTesting() == fresh.styledCapturesForTesting(), "step \(step)")
        }
    }

    @Test func toggleCommentUsesPercent() {
        let engine = TextViewEngine(theme: .standard())
        engine.text = "\\alpha\n"
        engine.language = .latex
        engine.textView.toggleComment(nil)
        #expect(engine.text == "% \\alpha\n")
        engine.textView.toggleComment(nil)
        #expect(engine.text == "\\alpha\n")
    }

    @Test func fencesInMarkdownAreColoured() {
        let text = "Intro\n\n```latex\nx % note\n```\n\n```tex\ny % more\n```\n"
        let engine = TextViewEngine(theme: .standard())
        engine.text = text
        engine.language = .markdown
        for comment in ["% note", "% more"] {
            let range = (text as NSString).range(of: comment)
            #expect(engine.styledCapturesForTesting()
                .contains("\(range.location)+\(range.length):\(SyntaxStyle.syntax(.comment))"))
        }
    }
}
