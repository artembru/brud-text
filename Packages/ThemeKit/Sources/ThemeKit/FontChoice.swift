import AppKit

/// The Settings window's font and page choices. Empty family names mean
/// the system fonts.
public struct FontChoice: Equatable, Sendable {
    public var sourceFamily = ""
    public var richFamily = ""
    public var richLineSpacingRatio = ThemeDefaults.richLineSpacingRatio
    public var richMaxLineWidthEms = ThemeDefaults.richMaxLineWidthEms

    public init(
        sourceFamily: String = "",
        richFamily: String = "",
        richLineSpacingRatio: CGFloat = ThemeDefaults.richLineSpacingRatio,
        richMaxLineWidthEms: CGFloat = ThemeDefaults.richMaxLineWidthEms
    ) {
        self.sourceFamily = sourceFamily
        self.richFamily = richFamily
        self.richLineSpacingRatio = richLineSpacingRatio
        self.richMaxLineWidthEms = richMaxLineWidthEms
    }

    /// The regular face of `family`, or nil for the system font or a family
    /// that isn't installed (a setting from another Mac).
    func font(family: String, size: CGFloat) -> NSFont? {
        guard !family.isEmpty else { return nil }
        return NSFontManager.shared.font(withFamily: family, traits: [], weight: 5, size: size)
    }

    /// Installed families, monospaced ones only for source mode.
    @MainActor
    public static func families(monospacedOnly: Bool) -> [String] {
        NSFontManager.shared.availableFontFamilies.filter { family in
            guard !family.hasPrefix(".") else { return false }
            guard monospacedOnly else { return true }
            return NSFontManager.shared.font(withFamily: family, traits: [], weight: 5, size: 12)?.isFixedPitch == true
        }
    }
}
