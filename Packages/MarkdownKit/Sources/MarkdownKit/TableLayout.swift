import AppKit
import ThemeKit

public extension NSAttributedString.Key {
    /// A table pipe that lays out as a tab to the next column stop.
    static let markdownTableTab = NSAttributedString.Key("BrudMarkdownTableTab")
    /// The delimiter row under a table header, drawn as a rule.
    static let markdownTableRule = NSAttributedString.Key("BrudMarkdownTableRule")
}

/// Draws a pipe table as aligned columns without changing its text: pipes
/// become tabs to computed column stops, the delimiter row becomes a rule
/// and the header is bold. The characters are untouched.
enum TableLayout {
    static func apply(table: NSRange, in storage: NSTextStorage, theme: Theme) {
        let text = storage.string as NSString
        var rows: [NSRange] = []
        text.enumerateSubstrings(in: table, options: [.byLines, .substringNotRequired]) { _, line, _, _ in
            if line.length > 0 { rows.append(line) }
        }
        guard rows.count >= 2 else { return }
        let headerFont = NSFontManager.shared.convert(theme.richBodyFont, toHaveTrait: .boldFontMask)
        let pipesByRow = rows.map { pipes(in: $0, text) }
        let widths = columnWidths(rows: rows, pipes: pipesByRow, text: text, theme: theme, headerFont: headerFont)
        let stops = tabStops(widths: widths, alignments: columnAlignments(text.substring(with: rows[1])))
        for (rowIndex, row) in rows.enumerated() {
            let paragraph = NSMutableParagraphStyle()
            paragraph.tabStops = stops
            paragraph.lineSpacing = theme.richLineSpacing
            if rowIndex == 1 {
                // The delimiter row collapses to a thin rule.
                paragraph.maximumLineHeight = TableMetrics.ruleRowHeight
                paragraph.minimumLineHeight = TableMetrics.ruleRowHeight
                storage.addAttribute(.markdownHidden, value: true, range: row)
                storage.addAttribute(.markdownTableRule, value: true, range: row)
            } else {
                markPipes(pipesByRow[rowIndex], of: row, in: storage)
                if rowIndex == 0 { storage.addAttribute(.font, value: headerFont, range: row) }
            }
            storage.addAttribute(.paragraphStyle, value: paragraph, range: row)
        }
    }

    /// A tab moves to the next stop right of the pen, so a leading pipe at
    /// the margin would skip the first column: the edge pipes are hidden and
    /// the pipes between cells become tabs.
    private static func markPipes(_ pipes: [Int], of row: NSRange, in storage: NSTextStorage) {
        for pipe in pipes {
            let isEdge = pipe == row.location || pipe == NSMaxRange(row) - 1
            storage.addAttribute(
                isEdge ? .markdownHidden : .markdownTableTab,
                value: true,
                range: NSRange(location: pipe, length: 1)
            )
        }
    }

    /// The widest cell in each column, plus padding (the delimiter row aside).
    private static func columnWidths(
        rows: [NSRange],
        pipes: [[Int]],
        text: NSString,
        theme: Theme,
        headerFont: NSFont
    ) -> [CGFloat] {
        var widths: [CGFloat] = []
        for (rowIndex, row) in rows.enumerated() where rowIndex != 1 {
            let font = rowIndex == 0 ? headerFont : theme.richBodyFont
            for (column, cell) in cells(of: row, pipes: pipes[rowIndex], text).enumerated() {
                let width = (cell.trimmingCharacters(in: .whitespaces) as NSString)
                    .size(withAttributes: [.font: font]).width + TableMetrics.cellPadding
                if column < widths.count { widths[column] = max(widths[column], width) } else { widths.append(width) }
            }
        }
        return widths
    }

    /// One stop per column after the first, which starts at the margin.
    private static func tabStops(widths: [CGFloat], alignments: [NSTextAlignment]) -> [NSTextTab] {
        var stops: [NSTextTab] = []
        var start = widths.first ?? 0
        for (column, width) in widths.enumerated().dropFirst() {
            let alignment = column < alignments.count ? alignments[column] : .left
            let location = switch alignment {
            case .center: start + width / 2
            case .right: start + width - TableMetrics.cellPadding / 2
            default: start
            }
            stops.append(NSTextTab(textAlignment: alignment, location: location))
            start += width
        }
        return stops
    }

    /// Offsets of the cell-separating pipes in a row (escaped pipes and
    /// pipes inside `code` are text).
    private static func pipes(in row: NSRange, _ text: NSString) -> [Int] {
        var result: [Int] = []
        var inCode = false
        var index = row.location
        while index < NSMaxRange(row) {
            let character = text.character(at: index)
            if character == 0x60 { inCode.toggle() } // `
            if character == 0x5C { index += 2; continue } // backslash escapes the next character
            if character == 0x7C, !inCode { result.append(index) } // |
            index += 1
        }
        return result
    }

    private static func cells(of row: NSRange, pipes: [Int], _ text: NSString) -> [String] {
        var bounds = pipes
        if bounds.first != row.location { bounds.insert(row.location - 1, at: 0) }
        if bounds.last != NSMaxRange(row) - 1 { bounds.append(NSMaxRange(row)) }
        return zip(bounds, bounds.dropFirst()).map { start, end in
            text.substring(with: NSRange(location: start + 1, length: max(0, end - start - 1)))
        }
    }

    private static func columnAlignments(_ delimiterRow: String) -> [NSTextAlignment] {
        delimiterRow.split(separator: "|", omittingEmptySubsequences: true).compactMap { cell in
            let spec = cell.trimmingCharacters(in: .whitespaces)
            guard spec.contains("-") else { return nil }
            switch (spec.hasPrefix(":"), spec.hasSuffix(":")) {
            case (true, true): return .center
            case (false, true): return .right
            default: return .left
            }
        }
    }
}

private enum TableMetrics {
    static let cellPadding: CGFloat = 24
    static let ruleRowHeight: CGFloat = 9
}
