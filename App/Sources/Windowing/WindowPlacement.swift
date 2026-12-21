import AppKit

extension NSWindow {
    /// Centres the window on the main screen's visible area. `center()` can
    /// pick a point off screen while the app is in the background.
    func centerOnScreen() {
        guard let screen = NSScreen.main?.visibleFrame else { return center() }
        setFrameOrigin(NSPoint(
            x: (screen.midX - frame.width / 2).rounded(),
            y: (screen.midY - frame.height / 2).rounded()
        ))
    }
}
