import Foundation

/// The light update check: the latest GitHub release, compared with the
/// running version. Reading the answer lives here, with tests; the request
/// is made by the app, the one network call it makes.
public enum UpdateCheck {
    public static let latestReleaseURL = URL(string: "https://api.github.com/repos/artembru/brud-text/releases/latest")
    public static let installCommand =
        "curl -fsSL https://raw.githubusercontent.com/artembru/brud-text/main/scripts/install.sh | bash"

    public struct Release: Equatable, Sendable {
        public let version: String
        public let pageURL: URL
    }

    /// The release in GitHub's answer when it is newer than `current`, else nil.
    public static func newerRelease(in data: Data, than current: String) -> Release? {
        guard let answer = try? JSONDecoder().decode(ReleaseAnswer.self, from: data),
              answer.draft != true, answer.prerelease != true,
              let latest = Version(answer.tagName), let running = Version(current), latest > running
        else { return nil }
        return Release(version: latest.description, pageURL: answer.htmlURL)
    }

    /// "1.2.3" or "v1.2.3"; missing parts count as 0.
    struct Version: Comparable, CustomStringConvertible {
        let parts: [Int]

        init?(_ text: String) {
            let trimmed = text.hasPrefix("v") ? String(text.dropFirst()) : text
            let numbers = trimmed.split(separator: ".").map { Int($0) }
            guard !numbers.isEmpty, numbers.count <= 3, numbers.allSatisfy({ $0 != nil }) else { return nil }
            parts = numbers.compactMap(\.self) + Array(repeating: 0, count: 3 - numbers.count)
        }

        static func < (lhs: Version, rhs: Version) -> Bool {
            lhs.parts.lexicographicallyPrecedes(rhs.parts)
        }

        var description: String {
            parts.map(String.init).joined(separator: ".")
        }
    }
}

/// The part of GitHub's latest-release answer the check reads.
private struct ReleaseAnswer: Decodable {
    let tagName: String
    let htmlURL: URL
    let draft: Bool?
    let prerelease: Bool?

    enum CodingKeys: String, CodingKey {
        case tagName = "tag_name"
        case htmlURL = "html_url"
        case draft, prerelease
    }
}
