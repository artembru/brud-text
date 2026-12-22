import Foundation

/// Which Brud Text this is. Development builds are a separate app, "Brud Text
/// Dev" (project.yml), and leave updates and file associations to the
/// released one.
enum AppIdentity {
    static let releasedBundleID = "com.brudastov.brudtext"

    /// The name in the menu bar and of the folder the session is kept in.
    static var name: String { name(from: Bundle.main.infoDictionary) }

    static var isDevelopment: Bool { isDevelopment(bundleID: Bundle.main.bundleIdentifier) }

    static func name(from info: [String: Any]?) -> String {
        info?["CFBundleName"] as? String ?? "Brud Text"
    }

    static func isDevelopment(bundleID: String?) -> Bool {
        bundleID != releasedBundleID
    }
}
