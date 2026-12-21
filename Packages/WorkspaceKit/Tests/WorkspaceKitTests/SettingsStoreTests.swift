import Foundation
import Testing
@testable import WorkspaceKit

struct SettingsStoreTests {
    private func freshStore() throws -> (SettingsStore, UserDefaults) {
        let suite = "brud-settings-tests-\(UUID().uuidString)"
        let defaults = try #require(UserDefaults(suiteName: suite))
        defaults.removePersistentDomain(forName: suite)
        return (SettingsStore(defaults: defaults), defaults)
    }

    @Test func defaultsWhenNothingIsStored() throws {
        let (store, _) = try freshStore()
        #expect(store.load() == AppSettings())
        // Nothing rewrites typed text unless the person asks for it.
        let defaults = AppSettings()
        #expect(!defaults.smartQuotes && !defaults.smartDashes && !defaults.textReplacement)
        #expect(defaults.checksSpelling && defaults.zoom == 1)
    }

    @Test func savedSettingsComeBack() throws {
        let (store, _) = try freshStore()
        var settings = AppSettings()
        settings.sourceFontSize = 15
        settings.markdownOpensInRichMode = true
        settings.appearance = .dark
        settings.smartQuotes = true
        settings.checksSpelling = false
        settings.zoom = 1.21
        settings.showsStatusBar = false
        store.save(settings)
        #expect(store.load() == settings)
    }

    @Test func missingKeysKeepTheirDefaults() throws {
        let (store, defaults) = try freshStore()
        defaults.set(Data(#"{"formatVersion": 1, "wrapsLines": false}"#.utf8), forKey: SettingsStore.key)
        let loaded = store.load()
        #expect(loaded.wrapsLines == false)
        #expect(loaded.sourceFontSize == AppSettings().sourceFontSize)
    }

    @Test func outOfRangeAndDamagedValuesAreSafe() throws {
        let (store, defaults) = try freshStore()
        defaults.set(Data(#"{"sourceFontSize": 400, "indentWidth": 0}"#.utf8), forKey: SettingsStore.key)
        #expect(store.load().sourceFontSize == AppSettings.fontSizes.upperBound)
        #expect(store.load().indentWidth == 1)
        defaults.set(Data(#"{"zoom": 40}"#.utf8), forKey: SettingsStore.key)
        #expect(store.load().zoom == AppSettings.zoomLevels.upperBound)
        defaults.set(Data("not json".utf8), forKey: SettingsStore.key)
        #expect(store.load() == AppSettings())
    }

    @Test func indentUnitFollowsTheSetting() {
        var settings = AppSettings()
        #expect(settings.indentUnit == "\t")
        settings.indentsWithTabs = false
        settings.indentWidth = 2
        #expect(settings.indentUnit == "  ")
    }
}
