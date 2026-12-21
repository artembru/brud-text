import AppKit
@testable import Brud_Text
import SwiftUI
import Testing
import WorkspaceKit

@MainActor
struct SettingsTests {
    private func throwawayController() throws -> SettingsController {
        let suite = "brud-app-settings-tests-\(UUID().uuidString)"
        let defaults = try #require(UserDefaults(suiteName: suite))
        defaults.removePersistentDomain(forName: suite)
        return SettingsController(store: SettingsStore(defaults: defaults))
    }

    @Test func settingsReachAnOpenDocument() throws {
        let url = FileManager.default.temporaryDirectory.appending(path: "brud-settings-\(UUID().uuidString).md")
        try Data("# Title\n\ntext\n".utf8).write(to: url)
        defer { try? FileManager.default.removeItem(at: url) }
        let document = try TextDocument(contentsOf: url, ofType: DocumentType.plainText)
        document.makeWindowControllers()
        let controller = try throwawayController()
        controller.settings.showsLineNumbers = false
        controller.settings.sourceFontSize = 18

        document.apply(controller.settings, theme: controller.theme)

        let window = try #require(document.windowControllers.first?.window?.contentView)
        let scrollView = try #require(firstView(of: NSScrollView.self, in: window) { $0.documentView is NSTextView })
        let textView = try #require(scrollView.documentView as? NSTextView)
        #expect(!scrollView.rulersVisible)
        #expect(textView.font?.pointSize == 18)
    }

    @Test func settingsWindowRenders() throws {
        let controller = try throwawayController()
        let hosting = NSHostingController(rootView: SettingsView(controller: controller))
        hosting.view.frame = NSRect(origin: .zero, size: hosting.view.fittingSize)
        hosting.view.layoutSubtreeIfNeeded()
        #expect(hosting.view.fittingSize.width >= 400)
        let rep = try #require(hosting.view.bitmapImageRepForCachingDisplay(in: hosting.view.bounds))
        hosting.view.cacheDisplay(in: hosting.view.bounds, to: rep)
        if let png = rep.representation(using: .png, properties: [:]),
           let folder = ProcessInfo.processInfo.environment["BRUD_SNAPSHOT_DIR"]
        {
            try png.write(to: URL(fileURLWithPath: folder).appending(path: "settings.png"))
        }
    }

    private func firstView<T: NSView>(of _: T.Type, in view: NSView, where test: (T) -> Bool) -> T? {
        if let match = view as? T, test(match) { return match }
        for subview in view.subviews {
            if let found = firstView(of: T.self, in: subview, where: test) { return found }
        }
        return nil
    }
}
