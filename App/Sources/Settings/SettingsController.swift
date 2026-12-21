import AppKit
import Observation
import SwiftUI
import ThemeKit
import WorkspaceKit

/// Holds the current settings, saves every change and applies it at once
/// to the app's appearance and every open document.
@MainActor
@Observable
final class SettingsController {
    static let shared = SettingsController()

    @ObservationIgnored private let store: SettingsStore
    @ObservationIgnored private var window: NSWindow?

    var settings: AppSettings {
        didSet {
            guard settings != oldValue else { return }
            store.save(settings)
            apply()
        }
    }

    /// Tests pass a store on a throwaway defaults suite, so they never
    /// touch the person's real settings.
    init(store: SettingsStore = SettingsStore()) {
        self.store = store
        settings = store.load()
    }

    /// The theme at the chosen font sizes, times the zoom.
    var theme: Theme {
        Theme.standard(
            editorFontSize: CGFloat(settings.sourceFontSize * settings.zoom),
            richFontSize: CGFloat(settings.richFontSize * settings.zoom)
        )
    }

    func apply() {
        NSApp.appearance = switch settings.appearance {
        case .system: nil
        case .light: NSAppearance(named: .aqua)
        case .dark: NSAppearance(named: .darkAqua)
        }
        for case let document as TextDocument in NSDocumentController.shared.documents {
            document.apply(settings, theme: theme)
        }
    }

    /// Brud Text ▸ Settings… (⌘,)
    func showWindow() {
        if window == nil {
            let hosting = NSHostingController(rootView: SettingsView(controller: self))
            let window = NSWindow(contentViewController: hosting)
            window.title = String(localized: "Settings")
            window.styleMask = [.titled, .closable]
            window.isRestorable = false
            window.center()
            self.window = window
        }
        window?.makeKeyAndOrderFront(nil)
    }
}
