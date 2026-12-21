import AppKit

/// One paragraph as WordprocessingML: its layout, then its styled runs.
@MainActor
enum DocxParagraph {
    static func xml(_ paragraph: Paragraph, in document: NSAttributedString, inTable: Bool) -> String {
        var runs = ""
        if paragraph.range.length > 0 {
            document.enumerateAttributes(in: paragraph.range) { attributes, range, _ in
                let text = (document.string as NSString).substring(with: range)
                runs += run(text, attributes)
            }
        }
        return "<w:p>\(properties(paragraph, in: document, inTable: inTable))\(runs)</w:p>"
    }

    private static func properties(_ paragraph: Paragraph, in document: NSAttributedString, inTable: Bool) -> String {
        var xml = "<w:spacing w:before=\"0\" w:after=\"0\" w:line=\"288\" w:lineRule=\"auto\"/>"
        if let style = paragraph.style, !inTable {
            let left = DocxWriter.twips(style.headIndent)
            let first = DocxWriter.twips(style.firstLineHeadIndent) - left
            if left != 0 || first != 0 {
                xml += first < 0
                    ? "<w:ind w:left=\"\(left)\" w:hanging=\"\(-first)\"/>"
                    : "<w:ind w:left=\"\(left)\" w:firstLine=\"\(first)\"/>"
            }
            if !style.tabStops.isEmpty {
                let stops = style.tabStops.map { "<w:tab w:val=\"left\" w:pos=\"\(DocxWriter.twips($0.location))\"/>" }
                xml += "<w:tabs>\(stops.joined())</w:tabs>"
            }
        }
        // An empty paragraph takes its height from the paragraph mark's font.
        if paragraph.range.length == 0, paragraph.range.location < document.length {
            let attributes = document.attributes(at: paragraph.range.location, effectiveRange: nil)
            xml += "<w:rPr>\(DocxRun.properties(attributes))</w:rPr>"
        }
        return "<w:pPr>\(xml)</w:pPr>"
    }

    private static func run(_ text: String, _ attributes: [NSAttributedString.Key: Any]) -> String {
        let properties = "<w:rPr>\(DocxRun.properties(attributes))</w:rPr>"
        let pieces = text.split(separator: "\t", omittingEmptySubsequences: false).map { piece in
            piece.isEmpty ? "" : "<w:t xml:space=\"preserve\">\(escaped(String(piece)))</w:t>"
        }
        return "<w:r>\(properties)\(pieces.joined(separator: "<w:tab/>"))</w:r>"
    }

    /// XML escapes; control characters are not allowed in XML at all.
    nonisolated static func escaped(_ text: String) -> String {
        var output = ""
        for scalar in text.unicodeScalars {
            switch scalar {
            case "&": output += "&amp;"
            case "<": output += "&lt;"
            case ">": output += "&gt;"
            case "\"": output += "&quot;"
            case _ where scalar.value < 0x20: continue
            default: output.unicodeScalars.append(scalar)
            }
        }
        return output
    }
}

/// Character formatting: font, size, weight, slant, lines and colours.
enum DocxRun {
    static func properties(_ attributes: [NSAttributedString.Key: Any]) -> String {
        var xml = ""
        if let font = attributes[.font] as? NSFont {
            let family = DocxParagraph.escaped(font.familyName ?? font.fontName)
            xml += "<w:rFonts w:ascii=\"\(family)\" w:hAnsi=\"\(family)\" w:cs=\"\(family)\"/>"
            let traits = font.fontDescriptor.symbolicTraits
            if traits.contains(.bold) { xml += "<w:b/>" }
            if traits.contains(.italic) { xml += "<w:i/>" }
        }
        if (attributes[.strikethroughStyle] as? Int ?? 0) != 0 { xml += "<w:strike/>" }
        if let color = hex(attributes[.foregroundColor]) { xml += "<w:color w:val=\"\(color)\"/>" }
        if let font = attributes[.font] as? NSFont { xml += "<w:sz w:val=\"\(Int((font.pointSize * 2).rounded()))\"/>" }
        if let fill = hex(attributes[.backgroundColor]) {
            xml += "<w:shd w:val=\"clear\" w:color=\"auto\" w:fill=\"\(fill)\"/>"
        }
        if (attributes[.underlineStyle] as? Int ?? 0) != 0 { xml += "<w:u w:val=\"single\"/>" }
        return xml
    }

    static func hex(_ value: Any?) -> String? {
        guard let color = (value as? NSColor)?.usingColorSpace(.sRGB), color.alphaComponent > 0.01 else { return nil }
        let channels = [color.redComponent, color.greenComponent, color.blueComponent]
        return channels.map { String(format: "%02X", Int(($0 * 255).rounded())) }.joined()
    }
}

/// Table cells gathered by row into a bordered Word table.
@MainActor
enum DocxTable {
    static func xml(_ cells: [TableCell]) -> String {
        guard let table = cells.first?.block.table else { return "" }
        let columns = max(table.numberOfColumns, 1)
        let border = cells.first.flatMap { DocxRun.hex($0.block.borderColor(for: .minX)) } ?? "C7C7C7"
        let edges = ["top", "left", "bottom", "right", "insideH", "insideV"].map {
            "<w:\($0) w:val=\"single\" w:sz=\"4\" w:space=\"0\" w:color=\"\(border)\"/>"
        }
        var xml = "<w:tbl><w:tblPr><w:tblW w:w=\"0\" w:type=\"auto\"/><w:tblBorders>\(edges.joined())</w:tblBorders>"
        xml += "<w:tblCellMar><w:left w:w=\"100\" w:type=\"dxa\"/><w:right w:w=\"100\" w:type=\"dxa\"/></w:tblCellMar>"
        xml += "<w:tblLook w:val=\"0000\"/></w:tblPr><w:tblGrid>"
        xml += String(repeating: "<w:gridCol/>", count: columns) + "</w:tblGrid>"
        let rows = Dictionary(grouping: cells, by: \.block.startingRow).sorted { $0.key < $1.key }
        for (_, rowCells) in rows {
            xml += "<w:tr>"
            for cell in rowCells.sorted(by: { $0.block.startingColumn < $1.block.startingColumn }) {
                let shading = DocxRun.hex(cell.block.backgroundColor).map {
                    "<w:shd w:val=\"clear\" w:color=\"auto\" w:fill=\"\($0)\"/>"
                } ?? ""
                xml += "<w:tc><w:tcPr><w:tcW w:w=\"0\" w:type=\"auto\"/>\(shading)</w:tcPr>\(cell.xml)</w:tc>"
            }
            xml += "</w:tr>"
        }
        return xml + "</w:tbl>"
    }
}
