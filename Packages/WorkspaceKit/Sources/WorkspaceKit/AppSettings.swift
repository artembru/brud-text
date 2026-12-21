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

    public init() {}

    /// Values a person can choose, so a damaged stored value cannot break layout.
    public static let fontSizes: ClosedRange<Double> = 9 ... 32
    public static let indentWidths: ClosedRange<Int> = 1 ... 8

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
