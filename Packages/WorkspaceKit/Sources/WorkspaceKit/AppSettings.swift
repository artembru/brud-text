import Foundation

/// Everything the Settings window changes. Stored as one versioned value.
public struct AppSettings: Codable, Equatable, Sendable {
    /// History: 1 = first version.
    public static let currentFormatVersion = 1

    public enum Appearance: String, Codable, CaseIterable, Sendable {
        case system
        case light
        case dark
    }

    public var formatVersion = AppSettings.currentFormatVersion
    public var sourceFontSize: Double = 13
    public var richFontSize: Double = 16
    public var showsLineNumbers = true
    public var wrapsLines = true
    public var showsMinimap = true
    public var markdownOpensInRichMode = false
    public var indentsWithTabs = true
    public var indentWidth = 4
    public var appearance: Appearance = .system
    // Typing: nothing rewrites what is typed unless the person turns it on.
    public var smartQuotes = false
    public var smartDashes = false
    public var textReplacement = false
    /// Spelling is checked in Markdown and plain text only.
    public var checksSpelling = true
    public var checksGrammar = false
    public var closesBrackets = true
    /// View ▸ Zoom: a factor on both font sizes; Actual Size sets it to 1.
    public var zoom: Double = 1
    public var showsStatusBar = true
    /// Font families; empty means the system font.
    public var sourceFontFamily = ""
    public var richFontFamily = ""
    /// Rich mode line height, as a multiple of the font size.
    public var richLineHeight: Double = 1.5
    /// Rich mode column width, in characters.
    public var pageWidth = 70
    /// Dots for spaces, arrows for tabs, marks at line ends (source mode).
    public var showsInvisibles = false
    /// Colours for code; off shows it in greys.
    public var usesSyntaxColors = true
    /// Saves an edited file a moment after typing stops. New notes stay in
    /// the session until they are saved with a name.
    public var savesAutomatically = false
    /// At launch, ask GitHub whether a newer release exists.
    public var checksForUpdates = true
    /// A release the person chose to skip; no reminder for it again.
    public var skippedUpdateVersion = ""
    /// The build that already offered to move its disk image to the Trash.
    public var installerCleanupAskedBuild = ""

    public init() {}

    /// Values a person can choose, so a damaged stored value cannot break layout.
    public static let fontSizes: ClosedRange<Double> = 9 ... 32
    public static let indentWidths: ClosedRange<Int> = 1 ... 8
    public static let zoomLevels: ClosedRange<Double> = 0.5 ... 3
    public static let lineHeights: ClosedRange<Double> = 1.2 ... 2.2
    public static let pageWidths: ClosedRange<Int> = 40 ... 120
    /// One Zoom In or Zoom Out step.
    public static let zoomStep = 1.1

    /// The text Tab and Shift Right insert.
    public var indentUnit: String {
        indentsWithTabs ? "\t" : String(repeating: " ", count: indentWidth)
    }

    /// Settings with every value inside its allowed range.
    public func clamped() -> AppSettings {
        var copy = self
        copy.sourceFontSize = min(max(sourceFontSize, Self.fontSizes.lowerBound), Self.fontSizes.upperBound)
        copy.richFontSize = min(max(richFontSize, Self.fontSizes.lowerBound), Self.fontSizes.upperBound)
        copy.indentWidth = min(max(indentWidth, Self.indentWidths.lowerBound), Self.indentWidths.upperBound)
        copy.zoom = min(max(zoom, Self.zoomLevels.lowerBound), Self.zoomLevels.upperBound)
        copy.richLineHeight = min(max(richLineHeight, Self.lineHeights.lowerBound), Self.lineHeights.upperBound)
        copy.pageWidth = min(max(pageWidth, Self.pageWidths.lowerBound), Self.pageWidths.upperBound)
        return copy
    }

    /// Missing keys keep their defaults, so adding a setting needs no migration.
    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        let defaults = AppSettings()
        formatVersion = try container.decodeIfPresent(Int.self, forKey: .formatVersion) ?? defaults.formatVersion
        sourceFontSize = try container.decodeIfPresent(Double.self, forKey: .sourceFontSize) ?? defaults.sourceFontSize
        richFontSize = try container.decodeIfPresent(Double.self, forKey: .richFontSize) ?? defaults.richFontSize
        showsLineNumbers = try container.decodeIfPresent(Bool.self, forKey: .showsLineNumbers) ?? defaults
            .showsLineNumbers
        wrapsLines = try container.decodeIfPresent(Bool.self, forKey: .wrapsLines) ?? defaults.wrapsLines
        showsMinimap = try container.decodeIfPresent(Bool.self, forKey: .showsMinimap) ?? defaults.showsMinimap
        markdownOpensInRichMode = try container.decodeIfPresent(Bool.self, forKey: .markdownOpensInRichMode)
            ?? defaults.markdownOpensInRichMode
        indentsWithTabs = try container.decodeIfPresent(Bool.self, forKey: .indentsWithTabs) ?? defaults.indentsWithTabs
        indentWidth = try container.decodeIfPresent(Int.self, forKey: .indentWidth) ?? defaults.indentWidth
        appearance = try container.decodeIfPresent(Appearance.self, forKey: .appearance) ?? defaults.appearance
        func flag(_ key: CodingKeys, _ fallback: Bool) throws -> Bool {
            try container.decodeIfPresent(Bool.self, forKey: key) ?? fallback
        }
        smartQuotes = try flag(.smartQuotes, defaults.smartQuotes)
        smartDashes = try flag(.smartDashes, defaults.smartDashes)
        textReplacement = try flag(.textReplacement, defaults.textReplacement)
        checksSpelling = try flag(.checksSpelling, defaults.checksSpelling)
        checksGrammar = try flag(.checksGrammar, defaults.checksGrammar)
        closesBrackets = try flag(.closesBrackets, defaults.closesBrackets)
        showsStatusBar = try flag(.showsStatusBar, defaults.showsStatusBar)
        zoom = try container.decodeIfPresent(Double.self, forKey: .zoom) ?? defaults.zoom
        showsInvisibles = try flag(.showsInvisibles, defaults.showsInvisibles)
        usesSyntaxColors = try flag(.usesSyntaxColors, defaults.usesSyntaxColors)
        savesAutomatically = try flag(.savesAutomatically, defaults.savesAutomatically)
        checksForUpdates = try flag(.checksForUpdates, defaults.checksForUpdates)
        skippedUpdateVersion = try container.decodeIfPresent(String.self, forKey: .skippedUpdateVersion) ?? ""
        installerCleanupAskedBuild = try container
            .decodeIfPresent(String.self, forKey: .installerCleanupAskedBuild) ?? ""
        sourceFontFamily = try container.decodeIfPresent(String.self, forKey: .sourceFontFamily) ?? ""
        richFontFamily = try container.decodeIfPresent(String.self, forKey: .richFontFamily) ?? ""
        richLineHeight = try container.decodeIfPresent(Double.self, forKey: .richLineHeight) ?? defaults.richLineHeight
        pageWidth = try container.decodeIfPresent(Int.self, forKey: .pageWidth) ?? defaults.pageWidth
    }
}

/// The one place settings are read and written (UserDefaults, one key).
public struct SettingsStore: @unchecked Sendable {
    // UserDefaults is thread-safe; it is not marked Sendable.
    private let defaults: UserDefaults
    static let key = "BrudTextSettings"

    public init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
    }

    /// The saved settings, or the defaults when there are none or they
    /// cannot be read (a newer format is read as far as it is understood).
    public func load() -> AppSettings {
        guard let data = defaults.data(forKey: Self.key),
              let settings = try? JSONDecoder().decode(AppSettings.self, from: data)
        else { return AppSettings() }
        return settings.clamped()
    }

    public func save(_ settings: AppSettings) {
        guard let data = try? JSONEncoder().encode(settings.clamped()) else { return }
        defaults.set(data, forKey: Self.key)
    }
}
