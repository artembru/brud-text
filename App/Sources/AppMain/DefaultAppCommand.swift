import AppKit
import UniformTypeIdentifiers

/// Asks macOS to open Markdown files with Brud Text. macOS shows its own
/// confirmation, so the person decides; the app never changes it silently.
@MainActor
enum DefaultAppCommand {
    static let markdownType = UTType(importedAs: "net.daringfireball.markdown", conformingTo: .plainText)

    static var isDefaultForMarkdown: Bool {
        NSWorkspace.shared.urlForApplication(toOpen: markdownType)?.standardizedFileURL
            == Bundle.main.bundleURL.standardizedFileURL
    }

    static func makeDefaultForMarkdown() {
        NSWorkspace.shared.setDefaultApplication(at: Bundle.main.bundleURL, toOpen: markdownType) { error in
            guard let error else { return }
            Task { @MainActor in showFailure(error) }
        }
    }

    private static func showFailure(_ error: Error) {
        let alert = NSAlert()
        alert.messageText = String(localized: "Brud Text couldn’t become the default app for Markdown files.")
        alert.informativeText = String(
            localized: "In Finder: Get Info on a Markdown file, choose Brud Text under Open With, then Change All."
        )
        alert.runModal()
        NSLog("Brud Text: setting the default Markdown app failed: %@", "\(error)")
    }
}
