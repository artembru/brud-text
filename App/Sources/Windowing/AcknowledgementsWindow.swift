import AppKit
import EditorKit
import ThemeKit

/// Brud Text ▸ Acknowledgements: the licenses of the open-source parts, as
/// their licenses require. Shown in a read-only editor.
@MainActor
enum AcknowledgementsWindow {
    private static var window: NSWindow?

    static func show() {
        if window == nil { window = make() }
        window?.makeKeyAndOrderFront(nil)
    }

    private static func make() -> NSWindow? {
        guard let url = Bundle.main.url(forResource: "Acknowledgements", withExtension: "txt"),
              let text = try? String(contentsOf: url, encoding: .utf8)
        else {
            NSLog("Brud Text: Acknowledgements.txt is missing from the app")
            return nil
        }
        let engine = TextViewEngine(theme: SettingsController.shared.theme)
        engine.text = text
        engine.showsLineNumbers = false
        engine.showsMinimap = false
        engine.isEditable = false
        let window = NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: 620, height: 560),
            styleMask: [.titled, .closable, .resizable, .miniaturizable],
            backing: .buffered,
            defer: false
        )
        window.title = String(localized: "Acknowledgements")
        window.contentView = engine.view
        window.isReleasedWhenClosed = false
        window.isRestorable = false
        // Kept alive with the window; the engine has no other owner.
        objc_setAssociatedObject(window, &engineKey, engine, .OBJC_ASSOCIATION_RETAIN)
        // center() can pick a point off screen while the app is in the
        // background; place it on the main screen's visible area instead.
        if let screen = NSScreen.main?.visibleFrame {
            window.setFrameOrigin(NSPoint(
                x: screen.midX - window.frame.width / 2,
                y: screen.midY - window.frame.height / 2
            ))
        }
        engine.scrollToTop()
        return window
    }

    private nonisolated(unsafe) static var engineKey = 0
}
