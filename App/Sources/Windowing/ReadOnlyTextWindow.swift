import AppKit
import EditorKit

/// A window showing text to read in a read-only editor: Acknowledgements
/// and Keyboard Shortcuts. One window per title, reused.
@MainActor
enum ReadOnlyTextWindow {
    private final class Entry {
        let window: NSWindow
        let engine: TextViewEngine

        init(window: NSWindow, engine: TextViewEngine) {
            self.window = window
            self.engine = engine
        }
    }

    private static var open: [String: Entry] = [:]

    static func show(title: String, text: String, language: EditorLanguage = .plainText) {
        let entry = open[title] ?? make(title: title)
        open[title] = entry
        entry.engine.text = text
        entry.engine.language = language
        entry.engine.scrollToTop()
        entry.window.makeKeyAndOrderFront(nil)
    }

    private static func make(title: String) -> Entry {
        let engine = TextViewEngine(theme: SettingsController.shared.theme)
        engine.showsLineNumbers = false
        engine.showsMinimap = false
        engine.isEditable = false
        let window = NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: 620, height: 560),
            styleMask: [.titled, .closable, .resizable, .miniaturizable],
            backing: .buffered,
            defer: false
        )
        window.title = title
        window.contentView = engine.view
        window.isReleasedWhenClosed = false
        window.isRestorable = false
        window.centerOnScreen()
        return Entry(window: window, engine: engine)
    }
}
