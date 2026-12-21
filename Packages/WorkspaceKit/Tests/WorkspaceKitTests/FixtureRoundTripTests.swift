import Foundation
import Testing
@testable import WorkspaceKit

/// Every committed Markdown fixture must survive decode and encode unchanged.
struct FixtureRoundTripTests {
    private static let markdownFixtures: URL = .init(fileURLWithPath: #filePath)
        .deletingLastPathComponent() // WorkspaceKitTests
        .deletingLastPathComponent() // Tests
        .deletingLastPathComponent() // WorkspaceKit
        .deletingLastPathComponent() // Packages
        .deletingLastPathComponent() // repository root
        .appending(path: "Fixtures/markdown")

    private static func fixtureNames() -> [String] {
        let names = (try? FileManager.default.contentsOfDirectory(atPath: markdownFixtures.path)) ?? []
        return names.filter { $0.hasSuffix(".md") }.sorted()
    }

    @Test func fixturesArePresent() {
        #expect(Self.fixtureNames().contains("blocks.md"))
    }

    @Test(arguments: fixtureNames())
    func fixtureRoundTripsByteForByte(name: String) throws {
        let bytes = try Data(contentsOf: Self.markdownFixtures.appending(path: name))
        let decoded = try TextFileCodec.decode(bytes)
        #expect(try TextFileCodec.encode(decoded.text, as: decoded.encoding) == bytes)
    }
}
