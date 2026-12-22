import AppKit
import Testing
@testable import ThemeKit

@MainActor
struct ThemeTests {
    @Test func standardThemeUsesFixedPitchFontAtDefaultSize() {
        let theme = Theme.standard()
        #expect(theme.editorFont.isFixedPitch)
        #expect(theme.editorFont.pointSize == ThemeDefaults.editorFontSize)
    }

    @Test func hexColoursAreSRGB() throws {
        let color = try #require(NSColor(hex: 0x1F80FF).usingColorSpace(.sRGB))
        #expect(abs(color.redComponent - 0x1F / 255) < 0.001)
        #expect(abs(color.greenComponent - 0x80 / 255) < 0.001)
        #expect(abs(color.blueComponent - 1) < 0.001)
    }

    @Test(arguments: [NSAppearance.Name.aqua, .darkAqua])
    func textIsReadableInBothAppearances(appearanceName: NSAppearance.Name) throws {
        let appearance = try #require(NSAppearance(named: appearanceName))
        let background = resolved(ColorToken.background, in: appearance)
        // WCAG: 7:1 for body text (AAA), 3:1 for secondary marks like line numbers.
        #expect(contrast(resolved(.ink, in: appearance), background) >= 7)
        #expect(contrast(resolved(.ink3, in: appearance), background) >= 3)
        #expect(contrast(resolved(.ink, in: appearance), resolved(.selection, in: appearance)) >= 7)
    }

    @Test(arguments: SyntaxRole.allCases, [NSAppearance.Name.aqua, .darkAqua])
    func codeColoursAreReadable(role: SyntaxRole, appearanceName: NSAppearance.Name) throws {
        let appearance = try #require(NSAppearance(named: appearanceName))
        let color = try #require(Theme.standard().color(for: role))
        // WCAG AA for text.
        #expect(contrast(resolved(color, in: appearance), resolved(.background, in: appearance)) >= 4.5)
    }

    /// Off means greys only: every colour's red, green and blue are close.
    @Test(arguments: SyntaxRole.allCases)
    func syntaxColorsOffIsGrey(role: SyntaxRole) throws {
        guard let color = Theme.standard(usesSyntaxColors: false).color(for: role) else { return }
        let grey = try resolved(color, in: #require(NSAppearance(named: .darkAqua)))
        let parts = [grey.redComponent, grey.greenComponent, grey.blueComponent]
        #expect((parts.max() ?? 1) - (parts.min() ?? 0) < 0.03)
    }

    @Test func tokensChangeWithAppearance() throws {
        let light = try #require(NSAppearance(named: .aqua))
        let dark = try #require(NSAppearance(named: .darkAqua))
        for token in ColorToken.allCases {
            #expect(luminance(resolved(token, in: light)) != luminance(resolved(token, in: dark)))
        }
    }

    private func resolved(_ token: ColorToken, in appearance: NSAppearance) -> NSColor {
        resolved(token.color, in: appearance)
    }

    private func resolved(_ dynamic: NSColor, in appearance: NSAppearance) -> NSColor {
        var color = NSColor.clear
        appearance.performAsCurrentDrawingAppearance {
            color = dynamic.usingColorSpace(.sRGB) ?? .clear
        }
        return color
    }

    private func luminance(_ color: NSColor) -> CGFloat {
        func channel(_ value: CGFloat) -> CGFloat {
            value <= 0.039_28 ? value / 12.92 : pow((value + 0.055) / 1.055, 2.4)
        }
        return 0.2126 * channel(color.redComponent) + 0.7152 * channel(color.greenComponent)
            + 0.0722 * channel(color.blueComponent)
    }

    private func contrast(_ first: NSColor, _ second: NSColor) -> CGFloat {
        let (lighter, darker) = (max(luminance(first), luminance(second)), min(luminance(first), luminance(second)))
        return (lighter + 0.05) / (darker + 0.05)
    }
}
