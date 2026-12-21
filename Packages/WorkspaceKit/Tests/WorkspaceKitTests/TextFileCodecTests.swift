import Foundation
import Testing
@testable import WorkspaceKit

struct TextFileCodecTests {
    private func roundTrip(_ bytes: Data) throws -> (DecodedText, Data) {
        let decoded = try TextFileCodec.decode(bytes)
        return try (decoded, TextFileCodec.encode(decoded.text, as: decoded.encoding))
    }

    @Test(arguments: [
        "plain ascii\n",
        "unicode: привет, 日本語, emoji 🙂\n",
        "windows\r\nline\r\nendings\r\n",
        "",
    ])
    func utf8RoundTripsByteForByte(original: String) throws {
        let bytes = Data(original.utf8)
        let (decoded, encoded) = try roundTrip(bytes)
        #expect(decoded.encoding == .utf8)
        #expect(encoded == bytes)
    }

    @Test func byteOrderMarkIsKeptOutOfTheText() throws {
        let bytes = Data([0xEF, 0xBB, 0xBF]) + Data("# Title\n".utf8)
        let (decoded, encoded) = try roundTrip(bytes)
        #expect(decoded.text == "# Title\n")
        #expect(decoded.encoding == .utf8WithBOM)
        #expect(encoded == bytes)
    }

    @Test(arguments: [
        (TextEncoding.utf16LittleEndian, [UInt8](arrayLiteral: 0xFF, 0xFE)),
        (.utf16BigEndian, [0xFE, 0xFF]),
    ])
    func utf16WithByteOrderMark(encoding: TextEncoding, mark: [UInt8]) throws {
        let text = "Grüße 🙂\r\n"
        let bytes = Data(mark) + (text.data(using: encoding.foundationEncoding) ?? Data())
        let (decoded, encoded) = try roundTrip(bytes)
        #expect(decoded.text == text)
        #expect(decoded.encoding == encoding)
        #expect(encoded == bytes)
    }

    @Test func westernFileFallsBackToWindowsLatin1() throws {
        let bytes = Data([0x63, 0x61, 0x66, 0xE9, 0x20, 0x80]) // "café €" in code page 1252
        let (decoded, encoded) = try roundTrip(bytes)
        #expect(decoded.text == "café €")
        #expect(decoded.encoding == .windowsLatin1)
        #expect(encoded == bytes)
    }

    @Test func anyByteDecodesAsLatin1AsALastResort() throws {
        let bytes = Data([0x41, 0x81, 0x8D, 0x42]) // undefined in code page 1252
        let (decoded, encoded) = try roundTrip(bytes)
        #expect(decoded.encoding == .isoLatin1)
        #expect(encoded == bytes)
    }

    @Test func binaryFilesAreRefused() {
        #expect(throws: TextFileError.binary) {
            try TextFileCodec.decode(Data([0x89, 0x50, 0x4E, 0x47, 0x00, 0x00]))
        }
    }

    @Test func textTheEncodingCannotHoldFailsToSave() {
        #expect(throws: TextFileError.notRepresentable(.windowsLatin1)) {
            try TextFileCodec.encode("日本", as: .windowsLatin1)
        }
    }

    @Test(arguments: [
        ("a\nb\n", LineEnding.lf),
        ("a\r\nb\r\n", .crlf),
        ("a\rb\r", .cr),
        ("a\r\nb\r\nc\n", .crlf),
        ("no breaks", .lf),
    ])
    func detectsTheMostCommonLineEnding(text: String, expected: LineEnding) {
        #expect(LineEnding.detect(in: text) == expected)
    }
}

struct ChosenFormatTests {
    @Test func lineEndingsConvertEveryKindOfBreak() {
        #expect(LineEnding.crlf.convert("a\nb\r\nc\rd") == "a\r\nb\r\nc\r\nd")
        #expect(LineEnding.lf.convert("a\r\nb\r") == "a\nb\n")
    }

    @Test func decodingAsAChosenEncoding() throws {
        let latin = Data([0x63, 0x61, 0x66, 0xE9]) // "café" in Latin 1
        #expect(try TextFileCodec.decode(latin, as: .isoLatin1).text == "café")
        #expect(throws: TextFileError.notRepresentable(.utf8)) { try TextFileCodec.decode(latin, as: .utf8) }
        let withMark = Data([0xEF, 0xBB, 0xBF, 0x68, 0x69])
        #expect(try TextFileCodec.decode(withMark, as: .utf8WithBOM).text == "hi")
    }
}
