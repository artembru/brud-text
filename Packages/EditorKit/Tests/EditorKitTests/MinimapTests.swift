import AppKit
@testable import EditorKit
import Testing
import ThemeKit

@MainActor
struct MinimapTests {
    private func laidOut(_ text: String, showsMinimap: Bool = true) throws -> (TextViewEngine, NSWindow) {
        let engine = TextViewEngine(theme: .standard())
        let window = NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: 700, height: 400),
            styleMask: [.titled],
            backing: .buffered,
            defer: false
        )
        window.contentView = engine.view
        engine.showsMinimap = showsMinimap
        engine.text = text
        try engine.textView.layoutManager?.ensureLayout(for: #require(engine.textView.textContainer))
        engine.view.layoutSubtreeIfNeeded()
        return (engine, window)
    }

    private func minimap(of engine: TextViewEngine) -> NSView? {
        engine.view.subviews.first { $0 is MinimapView }
    }

    @Test func aShortDocumentHasNoMinimap() throws {
        let (engine, _) = try laidOut("one line\n")
        #expect(minimap(of: engine)?.isHidden == true)
    }

    @Test func aLongDocumentShowsItBesideTheText() throws {
        let (engine, _) = try laidOut(String(repeating: "a line of text\n", count: 300))
        let map = try #require(minimap(of: engine))
        #expect(!map.isHidden)
        #expect(map.frame.width == MinimapMetrics.width)
        #expect(engine.scrollView.frame.maxX == map.frame.minX)
    }

    @Test func theSettingTurnsItOff() throws {
        let (engine, _) = try laidOut(String(repeating: "a line of text\n", count: 300), showsMinimap: false)
        #expect(minimap(of: engine)?.isHidden == true)
        #expect(engine.scrollView.frame.width == engine.view.bounds.width)
    }

    @Test func richModeHidesIt() throws {
        let (engine, _) = try laidOut("# Notes\n\n" + String(repeating: "A paragraph of text.\n\n", count: 200))
        engine.language = .markdown
        engine.view.layoutSubtreeIfNeeded()
        #expect(minimap(of: engine)?.isHidden == false)
        engine.mode = .rich
        engine.view.layoutSubtreeIfNeeded()
        #expect(minimap(of: engine)?.isHidden == true)
        engine.mode = .source
        engine.view.layoutSubtreeIfNeeded()
        #expect(minimap(of: engine)?.isHidden == false)
    }
}
