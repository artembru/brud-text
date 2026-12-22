import AppKit
@testable import EditorKit
import Testing
import ThemeKit

/// What the Finder preview draws for each language.
@MainActor
struct PreviewTests {
    private func drawnColor(_ engine: TextViewEngine, at location: Int) -> NSColor? {
        engine.textView.layoutManager?
            .temporaryAttribute(.foregroundColor, atCharacterIndex: location, effectiveRange: nil) as? NSColor
    }

    private func saturation(_ color: NSColor, _ appearance: NSAppearance.Name) -> CGFloat {
        var saturation: CGFloat = 0
        NSAppearance(named: appearance)?.performAsCurrentDrawingAppearance {
            saturation = color.usingColorSpace(.sRGB)?.saturationComponent ?? 0
        }
        return saturation
    }

    @Test(arguments: EditorLanguage.allCases.filter { $0 != .plainText && $0 != .markdown })
    func codeHasTheEditorsColours(language: EditorLanguage) throws {
        let sample = try #require(SyntaxRoleTests.samples[language])
        let text = try SyntaxRoleTests.text(of: sample.file)
        let theme = Theme.standard()
        let engine = TextViewEngine(theme: theme)
        engine.showPreview(of: text, language: language)
        engine.highlightVisibleTextForTesting(wholeDocument: true)
        #expect(!engine.isEditable && !engine.showsMinimap && engine.showsLineNumbers)
        #expect(engine.mode == .source)
        let string = try #require(sample.expected.first { $0.role == .string || $0.role == .attribute })
        let location = try #require(string.location(in: text))
        let drawn = try #require(drawnColor(engine, at: location))
        #expect(drawn == theme.color(for: string.role))
        #expect(saturation(drawn, .aqua) > 0.25)
        #expect(saturation(drawn, .darkAqua) > 0.25)
        #expect(engine.textView.font?.isFixedPitch == true)
        #expect(engine.wrapsLines)
    }

    @Test func markdownIsRichWithColouredCodeBlocks() async {
        await CodeGrammar.prepare(.python).value
        let text = "# Title\n\n```python\nx = 'hi'\n```\n"
        let theme = Theme.standard()
        let engine = TextViewEngine(theme: theme)
        engine.showPreview(of: text, language: .markdown)
        #expect(engine.mode == .rich)
        #expect(!engine.showsLineNumbers)
        let whole = NSRange(location: 0, length: (text as NSString).length)
        engine.highlighter?.highlightCodeFences(whole, in: text)
        #expect(drawnColor(engine, at: (text as NSString).range(of: "'hi'").location) == theme.color(for: .string))
    }

    @Test func plainTextShowsWithoutColours() {
        let engine = TextViewEngine(theme: .standard())
        engine.showPreview(of: "plain words", language: .plainText)
        #expect(engine.textView.string == "plain words")
        #expect(drawnColor(engine, at: 0) == nil)
    }
}

/// The file types the Finder preview asks for. Quick Look matches exact types.
struct PreviewTypesTests {
    private func previewTypes() throws -> Set<String> {
        let root = (0 ..< 5).reduce(URL(fileURLWithPath: #filePath)) { url, _ in url.deletingLastPathComponent() }
        let project = try String(contentsOf: root.appending(path: "project.yml"), encoding: .utf8)
        let list = try #require(project.components(separatedBy: "QLSupportedContentTypes:").last?
            .components(separatedBy: "QLSupportsSearchableItems").first)
        return Set(list.split(separator: "\n").compactMap { line in
            let item = line.trimmingCharacters(in: .whitespaces)
            return item.hasPrefix("- ") ? String(item.dropFirst(2)) : nil
        })
    }

    @Test func everyColouredLanguageMacOSAllowsIsListed() throws {
        #expect(try previewTypes() == [
            "net.daringfireball.markdown", "public.swift-source", "public.python-script", "public.shell-script",
            "public.zsh-script", "public.bash-script", "com.apple.terminal.shell-script",
            "com.netscape.javascript-source", "com.microsoft.typescript", "public.json", "public.geojson",
            "public.yaml", "public.css", "public.toml",
            "org.tug.tex", "org.tug.ltx", "org.tug.sty", "org.tug.cls",
        ])
    }

    /// macOS shows these better itself, or they would take over files that
    /// have nothing to do with code.
    @Test func otherTypesAreLeftAlone() throws {
        #expect(try previewTypes().isDisjoint(with: [
            "public.html", "public.svg-image", "public.mpeg-2-transport-stream", "public.comma-separated-values-text",
            "com.apple.property-list", "public.rtf", "public.plain-text", "public.text", "public.source-code",
            "public.script", "public.data",
        ]))
    }
}
