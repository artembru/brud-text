import AppKit
import UniformTypeIdentifiers

/// The formats File ▸ Export As writes, all with macOS's own writers.
public enum ExportFormat: String, CaseIterable, Sendable {
    case pdf
    case docx
    case doc
    case rtf
    case html

    public var fileExtension: String { rawValue }

    public var contentType: UTType {
        switch self {
        case .pdf: .pdf
        case .docx: UTType("org.openxmlformats.wordprocessingml.document") ?? .data
        case .doc: UTType("com.microsoft.word.doc") ?? .data
        case .rtf: .rtf
        case .html: .html
        }
    }

    /// The menu title.
    public var title: String {
        switch self {
        case .pdf: String(localized: "PDF…")
        case .docx: String(localized: "Word Document (.docx)…")
        case .doc: String(localized: "Word 97 Document (.doc)…")
        case .rtf: String(localized: "Rich Text (.rtf)…")
        case .html: String(localized: "Web Page (.html)…")
        }
    }
}

public enum ExportError: Error, LocalizedError {
    case writeFailed(ExportFormat)

    public var errorDescription: String? {
        switch self {
        case let .writeFailed(format):
            String(localized: "The document couldn’t be exported as \(format.fileExtension.uppercased()).")
        }
    }
}

/// Writes an exported document to a file.
@MainActor
public enum DocumentExport {
    public static func write(_ document: NSAttributedString, as format: ExportFormat, to url: URL) throws {
        if format == .pdf { return try writePDF(document, to: url) }
        let portable = portableFonts(document)
        do {
            let data = switch format {
            case .docx:
                DocxWriter.data(from: portable, pageSize: NSPrintInfo.shared.paperSize, margin: PDFLayout.margin)
            case .doc: try systemData(portable, .docFormat)
            case .rtf: try systemData(portable, .rtf)
            case .html, .pdf: try systemData(portable, .html)
            }
            try data.write(to: url, options: .atomic)
        } catch {
            throw ExportError.writeFailed(format)
        }
    }

    private static func systemData(
        _ document: NSAttributedString,
        _ type: NSAttributedString.DocumentType
    ) throws -> Data {
        try document.data(
            from: NSRange(location: 0, length: document.length),
            documentAttributes: [.documentType: type, .characterEncoding: String.Encoding.utf8.rawValue]
        )
    }

    /// Other apps and other computers don't have the system's own fonts:
    /// text goes out in Helvetica Neue and code in Menlo, which word
    /// processors know. A PDF embeds its fonts and keeps the originals.
    static func portableFonts(_ document: NSAttributedString) -> NSAttributedString {
        let portable = NSMutableAttributedString(attributedString: document)
        portable.enumerateAttribute(.font, in: NSRange(location: 0, length: portable.length)) { value, range, _ in
            guard let font = value as? NSFont else { return }
            let family = font
                .isFixedPitch ? "Menlo" : (font.familyName?.hasPrefix(".") == true ? "Helvetica Neue" : nil)
            guard let family else { return }
            portable.addAttribute(.font, value: NSFontManager.shared.convert(font, toFamily: family), range: range)
        }
        return portable
    }

    /// Lays the text out on A4 or Letter pages (the system's paper size) and
    /// prints them to a PDF file, without showing a print panel.
    private static func writePDF(_ document: NSAttributedString, to url: URL) throws {
        let printInfo = NSPrintInfo.shared.copy() as? NSPrintInfo ?? NSPrintInfo()
        printInfo.jobDisposition = .save
        printInfo.dictionary()[NSPrintInfo.AttributeKey.jobSavingURL] = url
        let operation = printOperation(for: document, printInfo: printInfo)
        operation.showsPrintPanel = false
        operation.showsProgressPanel = false
        guard operation.run(), FileManager.default.fileExists(atPath: url.path) else {
            throw ExportError.writeFailed(.pdf)
        }
    }

    /// File ▸ Print: the same pages as the PDF export, with the print panel.
    public static func printOperation(for document: NSAttributedString, printInfo: NSPrintInfo) -> NSPrintOperation {
        for edge in [\NSPrintInfo.topMargin, \.bottomMargin, \.leftMargin, \.rightMargin] {
            printInfo[keyPath: edge] = PDFLayout.margin
        }
        printInfo.horizontalPagination = .fit
        printInfo.verticalPagination = .automatic
        let width = printInfo.paperSize.width - PDFLayout.margin * 2
        // TextKit 1: the newer text system doesn't draw text tables.
        let textView = NSTextView(usingTextLayoutManager: false)
        textView.frame = NSRect(x: 0, y: 0, width: width, height: printInfo.paperSize.height)
        textView.textStorage?.setAttributedString(document)
        textView.drawsBackground = false
        textView.sizeToFit()
        return NSPrintOperation(view: textView, printInfo: printInfo)
    }
}

private enum PDFLayout {
    /// About 2 cm.
    static let margin: CGFloat = 56
}
