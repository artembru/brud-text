import AppKit
@testable import Brud_Text
import EditorKit
import Testing

/// Serialized: the last tests change the shared settings.
@MainActor
@Suite(.serialized)
struct TitleBarSwitchTests {
    private func open(_ name: String) throws -> (TextDocument, TitleBarSwitch) {
        let url = FileManager.default.temporaryDirectory.appending(path: "\(UUID().uuidString)-\(name)")
        try Data("# Title\n\ntext\n".utf8).write(to: url)
        defer { try? FileManager.default.removeItem(at: url) }
        let document = try TextDocument(contentsOf: url, ofType: DocumentType.plainText)
        document.makeWindowControllers()
        let titlebar = try #require(document.windowControllers.first?.window?.standardWindowButton(.closeButton)?
            .superview)
        let titleBarSwitch = try #require(titlebar.subviews.compactMap { $0 as? TitleBarSwitch }.first)
        return (document, titleBarSwitch)
    }

    /// The menu item of a View ▸ Language choice.
    private func choice(_ language: EditorLanguage) throws -> NSMenuItem {
        let item = NSMenuItem()
        item.tag = try #require(TextDocument.languages.firstIndex(of: language))
        return item
    }

    @Test func markdownShowsLivePreviewAndItSwitchesModes() throws {
        let (document, titleBarSwitch) = try open("note.md")
        #expect(!titleBarSwitch.isHidden)
        #expect(titleBarSwitch.purpose == .livePreview)
        #expect(titleBarSwitch.accessibilityLabel() == "Live Preview")
        titleBarSwitch.onToggle?(.livePreview, true)
        #expect(document.editorModeForTesting == .rich)
        document.setEditorModeForTesting(.source) // as ⇧⌘M would
        #expect(document.editorModeForTesting == .source)
        #expect(!titleBarSwitch.isOn)
    }

    @Test(arguments: EditorLanguage.allCases.filter { $0 != .plainText && $0 != .markdown })
    func everyColouredLanguageShowsSyntaxColors(language: EditorLanguage) throws {
        let (document, titleBarSwitch) = try open("file.txt")
        #expect(titleBarSwitch.isHidden)
        try document.chooseLanguage(choice(language))
        #expect(!titleBarSwitch.isHidden)
        #expect(titleBarSwitch.purpose == .syntaxColors)
        #expect(titleBarSwitch.isOn == SettingsController.shared.settings.usesSyntaxColors)
        #expect(titleBarSwitch.accessibilityLabel() == "Syntax Colors")
        #expect(titleBarSwitch.accessibilityValue() as? Bool == titleBarSwitch.isOn)
        #expect(titleBarSwitch.toolTip == "Syntax Colors (⌃⌘C)")
    }

    @Test func theSwitchFollowsTheLanguageAndTheFileName() throws {
        let (document, titleBarSwitch) = try open("notes.txt")
        #expect(titleBarSwitch.isHidden)
        let width = titleBarSwitch.intrinsicContentSize.width
        for (name, purpose) in [
            ("paper.tex", TitleBarSwitch.Purpose.syntaxColors), ("paper.md", .livePreview), ("paper.txt", nil),
        ] {
            document.fileURL = URL(filePath: "/tmp/\(name)") // as Save As does
            #expect(titleBarSwitch.purpose == purpose)
            #expect(titleBarSwitch.isHidden == (purpose == nil))
            // The tabs beside it must not move.
            #expect(titleBarSwitch.intrinsicContentSize.width == width)
        }
        try document.chooseLanguage(choice(.markdown))
        #expect(titleBarSwitch.purpose == .livePreview)
        try document.chooseLanguage(choice(.plainText))
        #expect(titleBarSwitch.isHidden)
    }

    /// A click must reach the control, not the window frame, and flip it.
    @Test func aClickTurnsLivePreviewOnAndOff() throws {
        let (document, titleBarSwitch) = try open("click.md")
        let window = try #require(document.windowControllers.first?.window)
        for width in [800, window.minSize.width] {
            window.setFrame(NSRect(x: 100, y: 100, width: width, height: 600), display: true)
            window.layoutIfNeeded() // the content may keep it a little wider
            titleBarSwitch.superview?.layoutSubtreeIfNeeded()
            #expect(titleBarSwitch.frame.width > 60 && titleBarSwitch.frame.height >= TitleBarSwitchLayout.target)
            let root = try #require(window.contentView?.superview)
            let center = titleBarSwitch.convert(
                NSPoint(x: titleBarSwitch.bounds.maxX - 8, y: titleBarSwitch.bounds.midY), to: nil
            )
            let hit = root.hitTest(root.convert(center, from: nil))
            #expect(hit === titleBarSwitch || hit?.isDescendant(of: titleBarSwitch) == true)
        }
        #expect(!titleBarSwitch.isOn)
        #expect(titleBarSwitch.accessibilityPerformPress())
        #expect(document.editorModeForTesting == .rich)
        #expect(titleBarSwitch.isOn)
    }

    /// The switch, View ▸ Syntax Colors (and so ⌃⌘C) and Settings are one
    /// setting, in every open window.
    @Test func allSyntaxColorsControlsAgree() throws {
        let shared = SettingsController.shared
        let before = shared.settings
        defer { shared.settings = before }
        shared.settings.usesSyntaxColors = true
        let opened = try [open("one.py"), open("two.tex")]
        opened.forEach { NSDocumentController.shared.addDocument($0.0) }
        defer { opened.forEach { $0.0.close() } }
        let delegate = AppDelegate()
        let menuItem = SettingToggle.syntaxColors.menuItem()

        func expectEverywhere(_ isOn: Bool) {
            #expect(shared.settings.usesSyntaxColors == isOn)
            #expect(opened.allSatisfy { $0.1.isOn == isOn })
            _ = delegate.validateMenuItem(menuItem)
            #expect(menuItem.state == (isOn ? .on : .off))
        }
        expectEverywhere(true)
        #expect(opened[0].1.accessibilityPerformPress())
        expectEverywhere(false)
        #expect(opened[1].1.accessibilityPerformPress())
        expectEverywhere(true)
        delegate.toggleSetting(menuItem)
        expectEverywhere(false)
        shared.settings.usesSyntaxColors = true // as the Settings switch does
        expectEverywhere(true)

        // Through the app's own menu bar, as a person does.
        let view = try #require(NSApp.mainMenu?.items.compactMap(\.submenu).first { $0.title == "View" })
        view.performActionForItem(at: view.indexOfItem(withTitle: "Syntax Colors"))
        expectEverywhere(false)
        let shortcut = try #require(NSEvent.keyEvent(
            with: .keyDown, location: .zero, modifierFlags: [.command, .control], timestamp: 0, windowNumber: 0,
            context: nil, characters: "c", charactersIgnoringModifiers: "c", isARepeat: false, keyCode: 8
        ))
        #expect(NSApp.mainMenu?.performKeyEquivalent(with: shortcut) == true)
        expectEverywhere(true)
    }
}
