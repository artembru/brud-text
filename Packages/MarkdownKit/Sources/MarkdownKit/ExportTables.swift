import AppKit

/// Pipe tables as real tables for export. Rich mode lays a table out with
/// tab stops, which other apps don't keep reliably; a text table becomes a
/// table in Word, RTF and HTML and draws with borders in a PDF.
@MainActor
enum ExportTables {
    private static let borderColor = NSColor(white: 0.78, alpha: 1)
    private static let headerColor = NSColor(white: 0.95, alpha: 1)
    private static let padding: CGFloat = 5

    /// Replaces each table in `document`, back to front; `clean` turns a
    /// cell's styled text into its exported text.
    static func convert(_ document: NSMutableAttributedString, clean: (NSAttributedString) -> NSAttributedString) {
        for rows in tables(in: document).reversed() {
            let text = document.string as NSString
            let span = NSRange(location: rows[0].location, length: NSMaxRange(rows[rows.count - 1]) - rows[0].location)
            let table = makeTable(rows: rows, in: document, clean: clean)
            document.replaceCharacters(in: text.lineRange(for: span), with: table)
        }
    }

    /// Runs of lines that rich mode laid out as table rows.
    private static func tables(in document: NSAttributedString) -> [[NSRange]] {
        var tables: [[NSRange]] = []
        var current: [NSRange] = []
        let text = document.string as NSString
        let all = NSRange(location: 0, length: text.length)
        text.enumerateSubstrings(in: all, options: [.byLines, .substringNotRequired]) { _, line, _, _ in
            if has(.markdownTableTab, in: line, document) || has(.markdownTableRule, in: line, document) {
                current.append(line)
            } else if !current.isEmpty {
                tables.append(current)
                current = []
            }
        }
        if !current.isEmpty { tables.append(current) }
        return tables
    }

    private static func makeTable(
        rows: [NSRange],
        in document: NSAttributedString,
        clean: (NSAttributedString) -> NSAttributedString
    ) -> NSAttributedString {
        let contentRows = rows.filter { !has(.markdownTableRule, in: $0, document) }
        let cellsByRow = contentRows.map { cells(of: $0, in: document, clean: clean) }
        let table = NSTextTable()
        table.numberOfColumns = cellsByRow.map(\.count).max() ?? 1
        table.collapsesBorders = true
        let result = NSMutableAttributedString()
        for (rowIndex, cells) in cellsByRow.enumerated() {
            // The row's first character is a hidden edge pipe: take only its look.
            let rowAttributes = document.attributes(at: contentRows[rowIndex].location, effectiveRange: nil)
                .filter { $0.key == .font || $0.key == .foregroundColor }
            for column in 0 ..< table.numberOfColumns {
                let position = CellPosition(row: rowIndex, column: column)
                let content = column < cells.count ? cells[column] : NSAttributedString()
                result.append(cell(content, at: position, of: table, rowAttributes: rowAttributes))
            }
        }
        return result
    }

    /// The text between the pipes that rich mode turned into tabs, cleaned
    /// and trimmed.
    private static func cells(
        of row: NSRange,
        in document: NSAttributedString,
        clean: (NSAttributedString) -> NSAttributedString
    ) -> [NSAttributedString] {
        var bounds: [Int] = [row.location]
        document.enumerateAttribute(.markdownTableTab, in: row) { value, range, _ in
            guard value != nil else { return }
            for pipe in range.location ..< NSMaxRange(range) { bounds.append(pipe) }
        }
        bounds.append(NSMaxRange(row))
        return zip(bounds, bounds.dropFirst()).map { start, end in
            let from = start == row.location ? start : start + 1
            return trimmed(clean(document.attributedSubstring(from: NSRange(location: from, length: end - from))))
        }
    }

    private static func cell(
        _ content: NSAttributedString,
        at position: CellPosition,
        of table: NSTextTable,
        rowAttributes: [NSAttributedString.Key: Any]
    ) -> NSAttributedString {
        let block = NSTextTableBlock(
            table: table,
            startingRow: position.row,
            rowSpan: 1,
            startingColumn: position.column,
            columnSpan: 1
        )
        block.setWidth(0.5, type: .absoluteValueType, for: .border)
        block.setBorderColor(borderColor)
        block.setWidth(padding, type: .absoluteValueType, for: .padding)
        if position.row == 0 { block.backgroundColor = headerColor }
        let paragraph = NSMutableParagraphStyle()
        paragraph.textBlocks = [block]
        let cell = NSMutableAttributedString(attributedString: content)
        cell.append(NSAttributedString(string: "\n", attributes: rowAttributes))
        cell.addAttribute(.paragraphStyle, value: paragraph, range: NSRange(location: 0, length: cell.length))
        return cell
    }

    private static func trimmed(_ text: NSAttributedString) -> NSAttributedString {
        let characters = text.string as NSString
        let content = characters.rangeOfCharacter(from: .whitespacesAndNewlines.inverted)
        guard content.location != NSNotFound else { return NSAttributedString() }
        let last = characters.rangeOfCharacter(from: .whitespacesAndNewlines.inverted, options: .backwards)
        return text.attributedSubstring(from: NSRange(
            location: content.location,
            length: NSMaxRange(last) - content.location
        ))
    }

    private static func has(_ key: NSAttributedString.Key, in range: NSRange, _ text: NSAttributedString) -> Bool {
        var found = false
        text.enumerateAttribute(key, in: range) { value, _, stop in
            if value != nil {
                found = true
                stop.pointee = true
            }
        }
        return found
    }
}

private struct CellPosition {
    let row: Int
    let column: Int
}
