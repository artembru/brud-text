import AppKit
import Testing
@testable import ThemeKit

@MainActor
struct ThemeTests {
    @Test func systemThemeUsesFixedPitchFontAtDefaultSize() {
        let theme = Theme.system()
        #expect(theme.editorFont.isFixedPitch)
        #expect(theme.editorFont.pointSize == ThemeDefaults.editorFontSize)
    }
}
