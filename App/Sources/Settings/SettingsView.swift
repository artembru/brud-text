import SwiftUI
import ThemeKit
import WorkspaceKit

/// The Settings window. SwiftUI is used here only (project rule).
struct SettingsView: View {
    @Bindable var controller: SettingsController

    private var lineHeight: String {
        controller.settings.richLineHeight.formatted(.number.precision(.fractionLength(1)))
    }

    var body: some View {
        TabView {
            page { appearanceSection; markdownSection }
                .tabItem { Label(String(localized: "General"), systemImage: "gearshape") }
            page { editorSection }
                .tabItem { Label(String(localized: "Editor"), systemImage: "text.cursor") }
            page { fontsSection }
                .tabItem { Label(String(localized: "Fonts"), systemImage: "textformat") }
            page { typingSection }
                .tabItem { Label(String(localized: "Typing"), systemImage: "keyboard") }
        }
        // The brand is monochrome: no accent colour on toggles and pickers.
        .tint(Color(nsColor: ColorToken.ink2.color))
        .frame(width: 460)
        .fixedSize()
    }

    private func page(@ViewBuilder _ content: () -> some View) -> some View {
        Form(content: content)
            .formStyle(.grouped)
    }

    private var fontsSection: some View {
        Section(String(localized: "Fonts and Page")) {
            FontFamilyPicker(
                title: String(localized: "Source font"),
                family: $controller.settings.sourceFontFamily,
                monospacedOnly: true
            )
            FontFamilyPicker(
                title: String(localized: "Live Preview font"),
                family: $controller.settings.richFontFamily,
                monospacedOnly: false
            )
            Stepper(
                String(localized: "Live Preview line height: \(lineHeight)"),
                value: $controller.settings.richLineHeight,
                in: AppSettings.lineHeights,
                step: 0.1
            )
            Stepper(
                String(localized: "Live Preview page width: \(controller.settings.pageWidth) characters"),
                value: $controller.settings.pageWidth,
                in: AppSettings.pageWidths,
                step: 5
            )
        }
    }

    private var editorSection: some View {
        Section(String(localized: "Editor")) {
            Stepper(
                String(localized: "Source font size: \(Int(controller.settings.sourceFontSize))"),
                value: $controller.settings.sourceFontSize,
                in: AppSettings.fontSizes
            )
            Stepper(
                String(localized: "Live Preview font size: \(Int(controller.settings.richFontSize))"),
                value: $controller.settings.richFontSize,
                in: AppSettings.fontSizes
            )
            Toggle(String(localized: "Show line numbers"), isOn: $controller.settings.showsLineNumbers)
            Toggle(String(localized: "Wrap lines"), isOn: $controller.settings.wrapsLines)
            Toggle(String(localized: "Show status bar"), isOn: $controller.settings.showsStatusBar)
            Toggle(String(localized: "Show invisible characters"), isOn: $controller.settings.showsInvisibles)
            Toggle(
                String(localized: "Save files automatically (new notes stay in the session)"),
                isOn: $controller.settings.savesAutomatically
            )
            Toggle(
                String(localized: "Show minimap (hidden when a document fits the window)"),
                isOn: $controller.settings.showsMinimap
            )
            Picker(String(localized: "Indent with"), selection: $controller.settings.indentsWithTabs) {
                Text(String(localized: "Tabs")).tag(true)
                Text(String(localized: "Spaces")).tag(false)
            }
            if !controller.settings.indentsWithTabs {
                Stepper(
                    String(localized: "Spaces per indent: \(controller.settings.indentWidth)"),
                    value: $controller.settings.indentWidth,
                    in: AppSettings.indentWidths
                )
            }
        }
    }

    private var typingSection: some View {
        Section(String(localized: "Typing")) {
            Toggle(String(localized: "Smart quotes"), isOn: $controller.settings.smartQuotes)
            Toggle(String(localized: "Smart dashes"), isOn: $controller.settings.smartDashes)
            Toggle(String(localized: "Text replacement"), isOn: $controller.settings.textReplacement)
            Toggle(
                String(localized: "Close brackets and quotes"),
                isOn: $controller.settings.closesBrackets
            )
            Toggle(
                String(localized: "Check spelling in Markdown and plain text"),
                isOn: $controller.settings.checksSpelling
            )
            Toggle(String(localized: "Check grammar too"), isOn: $controller.settings.checksGrammar)
                .disabled(!controller.settings.checksSpelling)
        }
    }

    private var markdownSection: some View {
        Section(String(localized: "Markdown")) {
            Toggle(
                String(localized: "Open Markdown files in Live Preview"),
                isOn: $controller.settings.markdownOpensInRichMode
            )
            if !AppIdentity.isDevelopment {
                Toggle(
                    String(localized: "Check for updates when Brud Text opens"),
                    isOn: $controller.settings.checksForUpdates
                )
                Button(String(localized: "Make Default for Text and Code Files…")) {
                    DefaultAppCommand.showWindow()
                }
            }
            Button(String(localized: "Finder Preview Settings…")) {
                // Login Items & Extensions, where Quick Look extensions are switched on or off.
                if let url = URL(string: "x-apple.systempreferences:com.apple.ExtensionsPreferences") {
                    NSWorkspace.shared.open(url)
                }
            }
        }
    }

    private var appearanceSection: some View {
        Section(String(localized: "Appearance")) {
            Picker(String(localized: "Appearance"), selection: $controller.settings.appearance) {
                Text(String(localized: "Match System")).tag(AppSettings.Appearance.system)
                Text(String(localized: "Light")).tag(AppSettings.Appearance.light)
                Text(String(localized: "Dark")).tag(AppSettings.Appearance.dark)
            }
            .pickerStyle(.segmented)
            .labelsHidden()
            Toggle(String(localized: "Syntax Colors"), isOn: $controller.settings.usesSyntaxColors)
        }
    }
}

/// A family picker; "System" stores an empty name.
private struct FontFamilyPicker: View {
    let title: String
    @Binding var family: String
    let monospacedOnly: Bool
    @State private var families: [String] = []

    var body: some View {
        Picker(title, selection: $family) {
            Text(String(localized: "System")).tag("")
            ForEach(families, id: \.self) { name in
                Text(name).tag(name)
            }
        }
        .onAppear { families = FontChoice.families(monospacedOnly: monospacedOnly) }
    }
}
