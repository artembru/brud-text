import AppKit
@testable import EditorKit
import Testing
import ThemeKit

@MainActor
struct CodeHighlightingTests {
    /// A comment or string in each language, and the style it should get.
    private struct Sample: Sendable {
        let language: EditorLanguage
        let text: String
        let fragment: String
        let style: SyntaxStyle

        init(_ language: EditorLanguage, _ text: String, _ fragment: String, _ style: SyntaxStyle) {
            self.language = language
            self.text = text
            self.fragment = fragment
            self.style = style
        }
    }

    private nonisolated static let samples: [Sample] = [
        Sample(.json, #"{"name": "Brud", "count": 3}"#, "\"Brud\"", .syntax(.string)),
        Sample(.html, "<p class=\"x\">hi</p><!-- note -->", "<!-- note -->", .syntax(.comment)),
        Sample(.toml, "# settings\nname = \"brud\"\n", "# settings", .syntax(.comment)),
        Sample(.css, "/* theme */ body { color: red; }", "/* theme */", .syntax(.comment)),
        Sample(.yaml, "# config\nname: brud\n", "# config", .syntax(.comment)),
        Sample(.javascript, "// greet\nconst a = 'hi';\n", "// greet", .syntax(.comment)),
        Sample(.python, "# greet\nname = 'brud'\n", "# greet", .syntax(.comment)),
        Sample(.typescript, "// typed\nconst n: number = 1;\n", "// typed", .syntax(.comment)),
        Sample(.tsx, "// view\nconst v = <div />;\n", "// view", .syntax(.comment)),
        Sample(.shell, "# run\necho \"hi\"\n", "# run", .syntax(.comment)),
        Sample(.swift, "// app\nlet name = \"brud\"\n", "// app", .syntax(.comment)),
    ]

    @Test(arguments: EditorLanguage.allCases.filter { ![.plainText, .markdown, .latex].contains($0) })
    func everyGrammarLoads(language: EditorLanguage) throws {
        let tree = try CodeSyntaxTree(language: language)
        tree.load("x")
    }

    @Test(arguments: 0 ..< samples.count)
    func commentsAndStringsAreStyled(index: Int) {
        let sample = Self.samples[index]
        let (language, text, fragment, expected) = (sample.language, sample.text, sample.fragment, sample.style)
        let engine = TextViewEngine(theme: .standard())
        engine.text = text
        engine.language = language
        #expect(engine.isHighlighting)
        let target = (text as NSString).range(of: fragment)
        let styles = engine.styledCapturesForTesting()
        #expect(
            styles.contains { $0.hasPrefix("\(target.location)+") && $0.hasSuffix(":\(expected)") },
            "\(language): \(styles)"
        )
    }

    @Test func richModeStaysMarkdownOnly() {
        let engine = TextViewEngine(theme: .standard())
        engine.text = "print('hi')\n"
        engine.language = .python
        engine.mode = .rich
        #expect(engine.mode == .source)
    }

    @Test(arguments: [
        ("notes.md", EditorLanguage.markdown), ("data.JSON", .json), ("index.htm", .html),
        ("Cargo.lock", .toml), ("style.css", .css), ("ci.yml", .yaml), ("app.jsx", .javascript),
        ("tool.py", .python), ("README", .plainText), ("photo.png", .plainText),
        ("api.ts", .typescript), ("View.tsx", .tsx), ("build.sh", .shell), (".zshrc", .shell),
        ("App.swift", .swift), ("schema.sql", .plainText),
        ("paper.tex", .latex), ("paper.ltx", .latex), ("house.STY", .latex), ("thesis.cls", .latex),
    ])
    func languageComesFromTheFileName(name: String, expected: EditorLanguage) {
        #expect(EditorLanguage(fileName: name) == expected)
    }

    @Test func codeFencesAreHighlightedInTheirLanguage() async {
        await CodeGrammar.prepare(.python).value
        let text = "Intro\n\n```python\n# note\nx = 'hi'\n```\n\n```\n# plain fence\n```\n"
        let engine = TextViewEngine(theme: .standard())
        engine.text = text
        engine.language = .markdown
        let comment = (text as NSString).range(of: "# note")
        let plain = (text as NSString).range(of: "# plain fence")
        let styles = engine.styledCapturesForTesting()
        #expect(styles.contains("\(comment.location)+\(comment.length):\(SyntaxStyle.syntax(.comment))"), "\(styles)")
        #expect(!styles.contains("\(plain.location)+\(plain.length):\(SyntaxStyle.syntax(.comment))"))
    }

    @Test(arguments: [
        ("py", EditorLanguage.python), ("bash", .shell), ("ts", .typescript), ("swift", .swift), ("latex", .latex), (
            "tex",
            .latex
        ),
    ])
    func fenceNamesMapToLanguages(name: String, expected: EditorLanguage) {
        #expect(EditorLanguage(fenceName: name) == expected)
        #expect(EditorLanguage(fenceName: "brainfuck") == nil)
    }
}

@MainActor
struct CodeGrammarCacheTests {
    @Test func aFenceLanguageCompilesInTheBackgroundAndRecolours() async {
        let text = "```yaml\nkey: value # note\n```\n"
        let engine = TextViewEngine(theme: .standard())
        engine.text = text
        engine.language = .markdown
        _ = engine.styledCapturesForTesting() // asks for YAML, which may not be compiled yet
        await CodeGrammar.prepare(.yaml).value
        #expect(CodeGrammar.isReady(.yaml))
        let note = (text as NSString).range(of: "# note")
        #expect(engine.styledCapturesForTesting()
            .contains("\(note.location)+\(note.length):\(SyntaxStyle.syntax(.comment))"))
    }

    @Test func aLanguageCompilesOnce() throws {
        let first = try CodeGrammar.configuration(for: .python)
        let second = try CodeGrammar.configuration(for: .python)
        #expect(first.highlights === second.highlights)
    }
}
