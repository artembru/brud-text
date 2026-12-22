import AppKit
import EditorKit
import QuartzCore
import ThemeKit

/// Drives the real editor engine in an off-screen window, the way a user
/// would: load a file, jump, scroll and type, measuring each step.
@MainActor
final class EditorBench {
    private let engine = TextViewEngine(theme: .standard())
    private let window = NSWindow(
        contentRect: NSRect(x: 0, y: 0, width: 900, height: 700),
        styleMask: [.titled, .resizable],
        backing: .buffered,
        defer: false
    )

    init() {
        window.contentView = engine.view
        window.orderBack(nil)
    }

    private var textView: NSTextView? {
        firstTextView(in: engine.view)
    }

    /// Loads `text` and returns the time until the first screen is drawn.
    func open(_ text: String) -> Double {
        measure {
            engine.text = text
            window.displayIfNeeded()
        }
    }

    func jumpToEnd() -> Double {
        let time = measure {
            textView?.scrollToEndOfDocument(nil)
            window.displayIfNeeded()
        }
        textView?.scrollToBeginningOfDocument(nil)
        window.displayIfNeeded()
        return time
    }

    /// Per-page times for `pages` page-downs.
    func pageDown(pages: Int) -> [Double] {
        (0 ..< pages).map { _ in
            measure {
                textView?.scrollPageDown(nil)
                window.displayIfNeeded()
            }
        }
    }

    /// Per-keystroke times for typing near the top of the document, where an
    /// edit invalidates the most layout below it.
    func type(keystrokes: Int) -> [Double] {
        textView?.scrollToBeginningOfDocument(nil)
        return (0 ..< keystrokes).map { offset in
            measure {
                textView?.insertText("x", replacementRange: NSRange(location: 10 + offset, length: 0))
                window.displayIfNeeded()
            }
        }
    }

    func highlight(as language: EditorLanguage) {
        engine.language = language
    }

    func switchToRichMode() {
        engine.mode = .rich
    }

    /// Includes the deferred highlighting pass, which runs on the next turn of
    /// the main run loop after an edit or scroll.
    private func firstTextView(in view: NSView) -> NSTextView? {
        if let textView = view as? NSTextView { return textView }
        return view.subviews.lazy.compactMap { self.firstTextView(in: $0) }.first
    }

    private func measure(_ work: () -> Void) -> Double {
        let start = CACurrentMediaTime()
        work()
        RunLoop.main.run(mode: .default, before: Date())
        return (CACurrentMediaTime() - start) * 1000
    }
}
