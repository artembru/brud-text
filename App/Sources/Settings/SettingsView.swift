import SwiftUI
import ThemeKit
import WorkspaceKit

/// The Settings window. SwiftUI is used here only (project rule).
struct SettingsView: View {
    @Bindable var controller: SettingsController

    var body: some View {
        Form {
            Section(String(localized: "Editor")) {
                Stepper(
                    String(localized: "Source font size: \(Int(controller.settings.sourceFontSize))"),
                    value: $controller.settings.sourceFontSize,
                    in: AppSettings.fontSizes
                )
                Stepper(
                    String(localized: "Rich mode font size: \(Int(controller.settings.richFontSize))"),
                    value: $controller.settings.richFontSize,
                    in: AppSettings.fontSizes
                )
                Toggle(String(localized: "Show line numbers"), isOn: $controller.settings.showsLineNumbers)
                Toggle(String(localized: "Wrap lines"), isOn: $controller.settings.wrapsLines)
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
            Section(String(localized: "Markdown")) {
                Toggle(
                    String(localized: "Open Markdown files in rich mode"),
                    isOn: $controller.settings.markdownOpensInRichMode
                )
                Button(String(localized: "Make Brud Text the Default for Markdown Files")) {
                    DefaultAppCommand.makeDefaultForMarkdown()
                }
                Button(String(localized: "Finder Preview Settings…")) {
                    // Login Items & Extensions, where Quick Look extensions are switched on or off.
                    if let url = URL(string: "x-apple.systempreferences:com.apple.ExtensionsPreferences") {
                        NSWorkspace.shared.open(url)
                    }
                }
            }
            Section(String(localized: "Appearance")) {
                Picker(String(localized: "Appearance"), selection: $controller.settings.appearance) {
                    Text(String(localized: "Match System")).tag(AppSettings.Appearance.system)
                    Text(String(localized: "Light")).tag(AppSettings.Appearance.light)
                    Text(String(localized: "Dark")).tag(AppSettings.Appearance.dark)
                }
                .pickerStyle(.segmented)
                .labelsHidden()
            }
        }
        .formStyle(.grouped)
        // The brand is monochrome: no accent colour on toggles and pickers.
        .tint(Color(nsColor: ColorToken.ink2.color))
        .frame(width: 440)
        .fixedSize()
    }
}
