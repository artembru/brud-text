import AppKit
@testable import Brud_Text
import EditorKit
import Testing
import WorkspaceKit

@MainActor
struct StatusBarTests {
    @Test func showsCountsPositionAndFormat() async {
        let engine = TextViewEngine(theme: .standard())
        engine.text = "one two\nthree\n"
        engine.language = .markdown
        let status = StatusBarController(engine: engine) { (.utf8WithBOM, .crlf) }
        await status.recount().value
        #expect(status.view.countsText == "3 words, 12 characters")
        engine.selectedRange = NSRange(location: 8, length: 0)
        status.update()
        #expect(status.view.detailsText == "Line 2, Column 1   Markdown   UTF-8 with BOM   CRLF")
        engine.selectedRange = NSRange(location: 0, length: 3)
        status.update()
        #expect(status.view.countsText == "1 of 3 words, 3 of 12 characters")
    }
}

@MainActor
struct TypingMenuTests {
    private func submenu(_ title: String, in menu: NSMenu) -> NSMenu? {
        menu.items.first { $0.submenu?.title == title }?.submenu
    }

    @Test func editAndViewMenusHaveTheNewCommands() throws {
        let menu = MainMenu.make()
        let edit = try #require(submenu(String(localized: "Edit"), in: menu))
        let substitutions = try #require(submenu(String(localized: "Substitutions"), in: edit))
        #expect(substitutions.items.map(\.tag) == [
            SettingToggle.smartQuotes,
            .smartDashes,
            .textReplacement,
            .closesBrackets,
        ].map(\.rawValue))
        let spelling = try #require(submenu(String(localized: "Spelling and Grammar"), in: edit))
        #expect(spelling.items.contains { $0.tag == SettingToggle.checksSpelling.rawValue })
        let view = try #require(submenu(String(localized: "View"), in: menu))
        let zoom = view.items.filter { $0.action == #selector(AppDelegate.zoomIn(_:)) }
        #expect(zoom.map(\.keyEquivalent) == ["+", "="])
        #expect(view.items.contains { $0.keyEquivalent == "0" && $0.action == #selector(AppDelegate.actualSize(_:)) })
    }

    @Test func everyToggleChangesItsOwnSetting() {
        for toggle in SettingToggle.allCases {
            var settings = AppSettings()
            let before = settings
            settings[keyPath: toggle.keyPath].toggle()
            #expect(settings != before)
        }
    }

    @Test func zoomScalesBothFontSizes() throws {
        let suite = "brud-zoom-tests-\(UUID().uuidString)"
        let defaults = try #require(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        let controller = SettingsController(store: SettingsStore(defaults: defaults))
        let normal = controller.theme.editorFont.pointSize
        controller.settings.zoom = 2
        #expect(controller.theme.editorFont.pointSize == normal * 2)
    }
}
