import Foundation
import Testing
@testable import WorkspaceKit

struct UpdateCheckTests {
    private func answer(_ tag: String, prerelease: Bool = false) -> Data {
        Data("""
        {"tag_name": "\(tag)", "html_url": "https://github.com/artembru/brud-text/releases/tag/\(tag)",
         "draft": false, "prerelease": \(prerelease), "assets": []}
        """.utf8)
    }

    @Test func aNewerReleaseIsReported() {
        let release = UpdateCheck.newerRelease(in: answer("v0.1.1"), than: "0.1.0")
        #expect(release?.version == "0.1.1")
        #expect(release?.pageURL.absoluteString.hasSuffix("/v0.1.1") == true)
    }

    @Test(arguments: [("v0.1.0", "0.1.0"), ("v0.1.0", "0.2.0"), ("v0.9.9", "0.10.0")])
    func theSameOrAnOlderReleaseIsNot(tag: String, current: String) {
        #expect(UpdateCheck.newerRelease(in: answer(tag), than: current) == nil)
    }

    @Test func prereleasesAndBadAnswersAreIgnored() {
        #expect(UpdateCheck.newerRelease(in: answer("v9.0.0", prerelease: true), than: "0.1.0") == nil)
        #expect(UpdateCheck.newerRelease(in: Data("not json".utf8), than: "0.1.0") == nil)
        #expect(UpdateCheck.newerRelease(in: answer("nightly"), than: "0.1.0") == nil)
    }

    @Test func versionsCompareByNumberNotText() throws {
        #expect(try #require(UpdateCheck.Version("0.10.0")) > #require(UpdateCheck.Version("0.9.9")))
        #expect(try #require(UpdateCheck.Version("v1")) == #require(UpdateCheck.Version("1.0.0")))
    }
}
