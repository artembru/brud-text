import AppKit
@testable import EditorKit
import Testing
import ThemeKit

@MainActor
struct ExportTests {
    private func engine(_ text: String, language: EditorLanguage) -> TextViewEngine {
        let engine = TextViewEngine(theme: .standard())
        engine.text = text
        engine.language = language
        return engine
    }

    private func temporaryURL(_ format: ExportFormat) -> URL {
        FileManager.default.temporaryDirectory
            .appending(path: "brud-export-\(UUID().uuidString).\(format.fileExtension)")
    }

    @Test(arguments: [ExportFormat.docx, .doc, .rtf, .html])
    func wordRTFAndHTMLReadBackWithoutMarkdownMarkers(format: ExportFormat) throws {
        let markdown = engine("# Title\n\nSome **bold** text.\n\n- [x] done\n", language: .markdown)
        let url = temporaryURL(format)
        defer { try? FileManager.default.removeItem(at: url) }

        try DocumentExport.write(markdown.exportDocument(), as: format, to: url)

        let readBack = try NSAttributedString(url: url, options: [:], documentAttributes: nil).string
        #expect(readBack.contains("Title"))
        #expect(readBack.contains("Some bold text."))
        #expect(!readBack.contains("#"))
        #expect(!readBack.contains("**"))
    }

    @Test func pdfIsWritten() throws {
        let markdown = engine(
            "# Title\n\n" + String(repeating: "A paragraph of text. ", count: 400),
            language: .markdown
        )
        let url = temporaryURL(.pdf)
        defer { try? FileManager.default.removeItem(at: url) }

        try DocumentExport.write(markdown.exportDocument(), as: .pdf, to: url)

        let data = try Data(contentsOf: url)
        #expect(data.starts(with: Data("%PDF".utf8)))
        #expect(data.count > 2000)
    }

    @Test func codeExportsInTheSourceFontWithColours() throws {
        let code = engine("# comment\nx = 'hi'\n", language: .python)
        let document = try code.exportDocument()
        #expect(document.string == "# comment\nx = 'hi'\n")
        #expect((document.attribute(.font, at: 0, effectiveRange: nil) as? NSFont)?.isFixedPitch == true)
        let comment = document.attribute(.foregroundColor, at: 0, effectiveRange: nil) as? NSColor
        let plain = document.attribute(.foregroundColor, at: 10, effectiveRange: nil) as? NSColor
        #expect(comment != plain)
    }
}

@MainActor
struct DocxWriterTests {
    @Test func wordFileIsAValidZipWithARealTable() throws {
        let engine = TextViewEngine(theme: .standard())
        engine.text = "# Title\n\n| A | B |\n| - | - |\n| 1 | 2 & 3 |\n"
        engine.language = .markdown
        let folder = FileManager.default.temporaryDirectory.appending(path: "brud-docx-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: folder) }
        let url = folder.appending(path: "table.docx")
        try DocumentExport.write(engine.exportDocument(), as: .docx, to: url)

        let unzip = Process()
        unzip.executableURL = URL(fileURLWithPath: "/usr/bin/unzip")
        unzip.arguments = ["-q", url.path, "-d", folder.path]
        try unzip.run()
        unzip.waitUntilExit()
        #expect(unzip.terminationStatus == 0)
        let xml = try String(contentsOf: folder.appending(path: "word/document.xml"), encoding: .utf8)
        #expect(xml.components(separatedBy: "<w:tc>").count - 1 == 4)
        #expect(xml.contains("2 &amp; 3"))
        #expect(try XMLDocument(xmlString: xml).rootElement()?.name == "w:document")
    }

    @Test func crcMatchesTheStandardCheckValue() {
        #expect(ZipArchive.crc32(Data("123456789".utf8)) == 0xCBF4_3926)
    }
}
