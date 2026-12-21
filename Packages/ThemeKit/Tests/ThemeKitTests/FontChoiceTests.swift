import AppKit
import Testing
@testable import ThemeKit

@MainActor
struct FontChoiceTests {
    @Test func chosenFamiliesAndPageReachTheTheme() {
        let theme = Theme.standard(
            editorFontSize: 13,
            richFontSize: 16,
            fonts: FontChoice(
                sourceFamily: "Menlo",
                richFamily: "Georgia",
                richLineSpacingRatio: 0.5,
                richMaxLineWidthEms: 30
            )
        )
        #expect(theme.editorFont.familyName == "Menlo")
        #expect(theme.richBodyFont.familyName == "Georgia")
        #expect(theme.headingFont(level: 1).familyName == "Georgia")
        #expect(theme.richLineSpacing == 8)
        #expect(theme.richMaxLineWidth == 480)
    }

    @Test func aMissingFamilyFallsBackToTheSystemFont() {
        let theme = Theme.standard(fonts: FontChoice(sourceFamily: "No Such Font 123"))
        #expect(theme.editorFont.isFixedPitch)
    }

    @Test func onlyMonospacedFamiliesForSource() {
        let families = FontChoice.families(monospacedOnly: true)
        #expect(families.contains("Menlo"))
        #expect(!families.contains("Georgia"))
    }
}
