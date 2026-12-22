import AppKit
@testable import EditorKit
import Testing
import ThemeKit

/// The minimap has the same colours as the text, and follows Syntax Colors.
@MainActor
struct MinimapColorTests {
    private func makeEngine(
        _ text: String, language: EditorLanguage, appearance: NSAppearance.Name = .aqua
    ) throws -> (TextViewEngine, NSWindow) {
        let engine = TextViewEngine(theme: .standard())
        let window = NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: 700, height: 200),
            styleMask: [.titled],
            backing: .buffered,
            defer: false
        )
        window.appearance = NSAppearance(named: appearance)
        window.contentView = engine.view
        engine.text = text
        engine.language = language
        try engine.textView.layoutManager?.ensureLayout(for: #require(engine.textView.textContainer))
        engine.view.layoutSubtreeIfNeeded()
        return (engine, window)
    }

    /// How many of the drawn pixels looked at (one in four) have a clear colour.
    private func colouredPixels(_ minimap: MinimapView) throws -> Int {
        let bitmap = try #require(minimap.bitmapImageRepForCachingDisplay(in: minimap.bounds))
        minimap.cacheDisplay(in: minimap.bounds, to: bitmap) // asks for the chunks
        minimap.renderMissingChunks()
        let drawn = try #require(minimap.bitmapImageRepForCachingDisplay(in: minimap.bounds))
        minimap.cacheDisplay(in: minimap.bounds, to: drawn)
        var count = 0
        for row in stride(from: 0, to: drawn.pixelsHigh, by: 2) {
            for column in stride(from: 0, to: drawn.pixelsWide, by: 2) {
                guard let color = drawn.colorAt(x: column, y: row)?.usingColorSpace(.sRGB) else { continue }
                if color.alphaComponent > 0.2, color.saturationComponent > 0.25 { count += 1 }
            }
        }
        return count
    }

    @Test(
        arguments: EditorLanguage.allCases.filter { $0 != .plainText && $0 != .markdown },
        [NSAppearance.Name.aqua, .darkAqua]
    )
    func itFollowsSyntaxColors(language: EditorLanguage, appearance: NSAppearance.Name) throws {
        let sample = try #require(SyntaxRoleTests.samples[language])
        let text = try String(repeating: SyntaxRoleTests.text(of: sample.file), count: 4)
        let (engine, window) = try makeEngine(text, language: language, appearance: appearance)
        defer { window.contentView = nil }
        #expect(!engine.minimap.isHidden)
        #expect(try colouredPixels(engine.minimap) > 5)

        let whole = NSRange(location: 0, length: engine.textLength)
        let highlighter = try #require(engine.highlighter)
        for usesSyntaxColors in [false, true] {
            let theme = Theme.standard(usesSyntaxColors: usesSyntaxColors)
            engine.apply(theme)
            let inText = highlighter.styledCaptures(in: whole, text: text).compactMap { $0.style.color(in: theme) }
            #expect(engine.minimap.colors(whole).map(\.color) == inText)
            #expect(try (colouredPixels(engine.minimap) > 5) == usesSyntaxColors)
        }
    }

    @Test func linesIndentedWithTabsHaveColours() throws {
        let (engine, window) = try makeEngine(
            String(repeating: "\t\treturn \"text\"\n", count: 100), language: .python
        )
        defer { window.contentView = nil }
        #expect(try colouredPixels(engine.minimap) > 5)
    }
}
