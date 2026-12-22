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

    /// View ▸ Syntax Colors and the Settings switch are one stored setting,
    /// and changing it recolours what is already open.
    @Test func syntaxColorsChangeOpenDocumentsAndAreRemembered() throws {
        let suite = "brud-syntax-colors-\(UUID().uuidString)"
        let defaults = try #require(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        let controller = SettingsController(store: SettingsStore(defaults: defaults))
        #expect(controller.settings.usesSyntaxColors)
        var documents: [TextDocument] = []
        defer { documents.forEach { $0.close() } }
        for name in ["one", "two"] {
            let url = FileManager.default.temporaryDirectory.appending(path: "brud-\(name)-\(UUID().uuidString).sh")
            try Data("echo 'hi' # note\n".utf8).write(to: url)
            defer { try? FileManager.default.removeItem(at: url) }
            let document = try TextDocument(contentsOf: url, ofType: DocumentType.plainText)
            NSDocumentController.shared.addDocument(document)
            document.makeWindowControllers()
            documents.append(document)
        }
        for isOn in [false, true, false] {
            controller.settings.usesSyntaxColors = isOn
            for document in documents {
                let exported = try #require(document.editor).exportDocument()
                let color = try #require(
                    exported.attribute(.foregroundColor, at: 6, effectiveRange: nil) as? NSColor
                )
                #expect((color.saturationComponent > 0.3) == isOn)
            }
        }
        #expect(!SettingsStore(defaults: defaults).load().usesSyntaxColors)
    }

    @Test func theViewMenuAndSettingsShareSyntaxColors() throws {
        let shared = SettingsController.shared
        let before = shared.settings
        defer { shared.settings = before }
        let view = try #require(MainMenu.make().items.compactMap(\.submenu).first { $0.title == "View" })
        let item = try #require(view.items.first { $0.title == "Syntax Colors" })
        #expect(!item.keyEquivalent.isEmpty)
        let delegate = AppDelegate()
        for expected in [!before.usesSyntaxColors, before.usesSyntaxColors] {
            delegate.toggleSetting(item)
            #expect(shared.settings.usesSyntaxColors == expected)
            #expect(delegate.validateMenuItem(item))
            #expect(item.state == (expected ? .on : .off))
        }
        shared.settings.usesSyntaxColors = false // as the Settings switch does
        _ = delegate.validateMenuItem(item)
        #expect(item.state == .off)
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
