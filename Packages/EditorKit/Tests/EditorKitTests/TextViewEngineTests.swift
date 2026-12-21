import AppKit
@testable import EditorKit
import Testing
import ThemeKit

@MainActor
struct TextViewEngineTests {
    @Test func textRoundTripsUnchanged() {
        let engine = TextViewEngine(theme: .system())
        let original = "# Title\r\n\n- item \"quoted\" -- dash\n"
        engine.text = original
        #expect(engine.text == original)
    }

    @Test func selectionIsKept() {
        let engine = TextViewEngine(theme: .system())
        engine.text = "hello world"
        engine.selectedRange = NSRange(location: 6, length: 5)
        #expect(engine.selectedRange == NSRange(location: 6, length: 5))
    }
}
