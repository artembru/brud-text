import AppKit
@testable import Brud_Text
import Testing

/// A development build must leave the installed app alone.
@MainActor
struct AppIdentityTests {
    private let releasedOnly = [
        #selector(AppDelegate.checkForUpdates(_:)),
        #selector(AppDelegate.makeDefaultForTextAndCode(_:)),
    ]

    @Test func onlyTheReleasedIdentifierIsTheReleasedApp() {
        #expect(!AppIdentity.isDevelopment(bundleID: "com.brudastov.brudtext"))
        #expect(AppIdentity.isDevelopment(bundleID: "com.brudastov.brudtext.dev"))
        #expect(AppIdentity.name(from: ["CFBundleName": "Brud Text Dev"]) == "Brud Text Dev")
    }

    @Test func updatesAndTheMarkdownDefaultAreOnlyInTheReleasedApp() {
        let released = MainMenu.appMenu(isDevelopment: false).items.compactMap(\.action)
        let development = MainMenu.appMenu(isDevelopment: true).items.compactMap(\.action)
        #expect(releasedOnly.allSatisfy(released.contains))
        #expect(!releasedOnly.contains(where: development.contains))
    }

    #if DEBUG
        @Test func aDebugBuildIsTheDevelopmentAppAndClaimsNoFiles() throws {
            #expect(Bundle.main.bundleIdentifier == "com.brudastov.brudtext.dev")
            #expect(AppIdentity.name == "Brud Text Dev")
            let types = try #require(
                Bundle.main.object(forInfoDictionaryKey: "CFBundleDocumentTypes") as? [[String: Any]]
            )
            #expect(types.allSatisfy { $0["LSHandlerRank"] as? String == "None" })
        }
    #endif
}
