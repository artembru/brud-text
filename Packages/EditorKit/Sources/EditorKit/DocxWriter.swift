import AppKit

/// Writes a Word (.docx) file. The system's own writer drops tables, so this
/// one builds the WordprocessingML itself: paragraphs with their indents and
/// tab stops, styled runs, and text tables as Word tables.
@MainActor
enum DocxWriter {
    static func data(from document: NSAttributedString, pageSize: NSSize, margin: CGFloat) -> Data {
        let body = DocxBody(document: document).xml
        let section = """
        <w:sectPr><w:pgSz w:w="\(twips(pageSize.width))" w:h="\(twips(pageSize.height))"/>\
        <w:pgMar w:top="\(twips(margin))" w:right="\(twips(margin))" w:bottom="\(twips(margin))" \
        w:left="\(twips(margin))" w:header="0" w:footer="0" w:gutter="0"/></w:sectPr>
        """
        let documentXML = """
        <?xml version="1.0" encoding="UTF-8" standalone="yes"?>
        <w:document xmlns:w="http://schemas.openxmlformats.org/wordprocessingml/2006/main">\
        <w:body>\(body)\(section)</w:body></w:document>
        """
        return ZipArchive.stored([
            ZipArchive.Entry(name: "[Content_Types].xml", data: Data(DocxPackage.contentTypes.utf8)),
            ZipArchive.Entry(name: "_rels/.rels", data: Data(DocxPackage.relationships.utf8)),
            ZipArchive.Entry(name: "word/document.xml", data: Data(documentXML.utf8)),
        ])
    }

    /// Word measures in twentieths of a point.
    static func twips(_ points: CGFloat) -> Int {
        Int((points * 20).rounded())
    }
}

private enum DocxPackage {
    static let contentTypes = """
    <?xml version="1.0" encoding="UTF-8" standalone="yes"?>
    <Types xmlns="http://schemas.openxmlformats.org/package/2006/content-types">\
    <Default Extension="rels" ContentType="application/vnd.openxmlformats-package.relationships+xml"/>\
    <Default Extension="xml" ContentType="application/xml"/>\
    <Override PartName="/word/document.xml" \
    ContentType="application/vnd.openxmlformats-officedocument.wordprocessingml.document.main+xml"/></Types>
    """

    static let relationships = """
    <?xml version="1.0" encoding="UTF-8" standalone="yes"?>
    <Relationships xmlns="http://schemas.openxmlformats.org/package/2006/relationships">\
    <Relationship Id="rId1" \
    Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/officeDocument" \
    Target="word/document.xml"/></Relationships>
    """
}

/// The body: paragraphs in order, with runs of table cells gathered into tables.
@MainActor
private struct DocxBody {
    let document: NSAttributedString

    var xml: String {
        var output = ""
        var pendingCells: [TableCell] = []
        for paragraph in paragraphs() {
            if let block = paragraph.style?.textBlocks.first as? NSTextTableBlock {
                if let table = pendingCells.first?.block.table, table !== block.table {
                    output += DocxTable.xml(pendingCells)
                    pendingCells = []
                }
                pendingCells.append(TableCell(
                    block: block,
                    xml: DocxParagraph.xml(paragraph, in: document, inTable: true)
                ))
                continue
            }
            if !pendingCells.isEmpty {
                output += DocxTable.xml(pendingCells)
                pendingCells = []
            }
            output += DocxParagraph.xml(paragraph, in: document, inTable: false)
        }
        if !pendingCells.isEmpty { output += DocxTable.xml(pendingCells) }
        return output
    }

    /// Each paragraph's range without its line break, and its style.
    private func paragraphs() -> [Paragraph] {
        var result: [Paragraph] = []
        let text = document.string as NSString
        let all = NSRange(location: 0, length: text.length)
        text.enumerateSubstrings(in: all, options: [.byParagraphs, .substringNotRequired]) { _, range, enclosing, _ in
            let style = enclosing.length > 0
                ? document.attribute(.paragraphStyle, at: enclosing.location, effectiveRange: nil) as? NSParagraphStyle
                : nil
            result.append(Paragraph(range: range, style: style))
        }
        return result
    }
}

struct Paragraph {
    let range: NSRange
    let style: NSParagraphStyle?
}

struct TableCell {
    let block: NSTextTableBlock
    let xml: String
}
