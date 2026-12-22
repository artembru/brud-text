import Foundation
import Testing
@testable import WorkspaceKit

struct PreviewTextTests {
    private func preview(_ data: Data, limit: Int) throws -> PreviewText {
        let url = FileManager.default.temporaryDirectory.appending(path: "preview-\(UUID().uuidString)")
        try data.write(to: url)
        defer { try? FileManager.default.removeItem(at: url) }
        return try PreviewText(contentsOf: url, characterLimit: limit)
    }

    @Test func aShortFileIsWhole() throws {
        let short = try preview(Data("let a = 1\n".utf8), limit: 10)
        #expect(short.text == "let a = 1\n")
        #expect(!short.isTruncated)
        #expect(try preview(Data(), limit: 10).text.isEmpty)
    }

    @Test func aLongFileIsCut() throws {
        let long = try preview(Data(String(repeating: "x", count: 100).utf8), limit: 10)
        #expect(long.text == String(repeating: "x", count: 10))
        #expect(long.isTruncated)
    }

    /// Wherever the bytes or characters are cut, the text stays readable.
    @Test(arguments: ["é", "€", "🙂", "e\u{301}"], 0 ..< 4)
    func aCutNeverSplitsACharacter(character: String, offset: Int) throws {
        let text = String(repeating: "a", count: offset) + String(repeating: character, count: 200)
        let cut = try preview(Data(text.utf8), limit: 21)
        #expect(cut.isTruncated)
        #expect(!cut.text.isEmpty)
        #expect(text.hasPrefix(cut.text), "\(cut.text)")
    }

    @Test func otherEncodingsAreReadable() throws {
        let latin = try #require("# café\n".data(using: .windowsCP1252))
        #expect(try preview(latin, limit: 100).text == "# café\n")
        let wide = try #require("# café\n".data(using: .utf16LittleEndian))
        #expect(try preview(Data([0xFF, 0xFE]) + wide, limit: 100).text == "# café\n")
        // Not valid in UTF-8, though most of it is.
        #expect(try preview(Data("echo ".utf8) + Data([0xE9, 0x0A]), limit: 100).text == "echo é\n")
    }

    @Test func aBinaryFileIsRefused() {
        #expect(throws: TextFileError.binary) { try preview(Data([1, 0, 2, 0]), limit: 100) }
    }
}
