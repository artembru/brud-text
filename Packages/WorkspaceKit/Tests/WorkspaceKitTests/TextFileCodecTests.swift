import Foundation
import Testing
@testable import WorkspaceKit

struct TextFileCodecTests {
    @Test(arguments: [
        "plain ascii\n",
        "unicode: привет, 日本語, emoji 🙂\n",
        "windows\r\nline\r\nendings\r\n",
        "\u{FEFF}starts with a byte-order mark\n",
        "",
    ])
    func roundTripKeepsEveryByte(original: String) throws {
        let bytes = Data(original.utf8)
        let decoded = try TextFileCodec.decode(bytes)
        #expect(TextFileCodec.encode(decoded) == bytes)
    }

    @Test func invalidUTF8Throws() {
        let invalid = Data([0x66, 0x6F, 0xFF, 0xFE, 0x6F])
        #expect(throws: TextFileError.notUTF8) {
            try TextFileCodec.decode(invalid)
        }
    }
}
