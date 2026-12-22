import AppKit
@testable import EditorKit
import Testing
import ThemeKit

/// Every highlighted language tells the same things apart. The samples are
/// the files in `Fixtures/code`.
@MainActor
struct SyntaxRoleTests {
    /// A piece of the sample, found by the text around it, and its role.
    /// "local ‹step›" is the "step" that follows "local ".
    struct Expectation {
        let context: String
        let role: SyntaxRole

        init(_ context: String, _ role: SyntaxRole) {
            self.context = context
            self.role = role
        }

        func location(in text: String) -> Int? {
            let parts = context.components(separatedBy: CharacterSet(charactersIn: "‹›"))
            guard parts.count == 3 else { return nil }
            let range = (text as NSString).range(of: parts.joined())
            return range.location == NSNotFound ? nil : range.location + (parts[0] as NSString).length
        }
    }

    static let samples: [EditorLanguage: (file: String, expected: [Expectation])] = [
        .shell: ("backup.sh", [
            .init("‹# Pretends›", .comment), .init("‹set› -euo", .call), .init("set ‹-euo›", .attribute),
            .init("source_name‹=›", .operator), .init("‹source_name›=", .variable),
            .init("=‹\"photos\"›", .string), .init("keep_days=‹30›", .number), .init("count=‹0›", .number),
            .init("‹describe›() {", .definition), .init("describe‹()›", .punctuation),
            .init("‹local› step", .call), .init("local ‹step›", .variable), .init("‹echo› \"Step", .call),
            .init("\"Step ‹$step›", .variable), .init("\"Step $‹step›", .variable), .init("‹describe› 1", .call),
            .init("‹for› album", .keyword), .init("album ‹in› spring", .keyword), .init("‹do›\n", .keyword),
            .init("count ‹+› 1", .operator), .init("+ ‹1›))", .number), .init("‹if› [", .keyword),
            .init("‹-gt› 2", .attribute), .init("-gt ‹2›", .number), .init("; ‹then›", .keyword),
            .init("‹fi›\n", .keyword),
        ]),
        .swift: ("Model.swift", [
            .init("‹import› Foundation", .keyword), .init("‹/// A book›", .comment),
            .init("struct ‹Book›", .definition),
            .init("Book: ‹Codable›", .type), .init("‹let› id", .keyword), .init("let id‹:›", .punctuation),
            .init("let ‹id›", .variable), .init("* ‹1.5›", .number), .init("‹*› 1.5", .operator),
            .init("‹private› let", .keyword), .init("func ‹add›", .definition), .init("‹book›: Book", .parameter),
            .init("books.‹append›", .call), .init("title: ‹\"The Quiet›", .string), .init("‹print›(shelf", .call),
        ]),
        .python: ("analysis.py", [
            .init("‹\"\"\"Summarise›", .string), .init("‹from› dataclasses", .keyword),
            .init("‹FREEZING› = 0.0", .number), .init("FREEZING ‹=› 0.0", .operator), .init("= ‹0.0›", .number),
            .init("class ‹Reading›", .definition), .init("day: ‹str›", .type), .init("def ‹summary›", .definition),
            .init("summary(‹readings›", .parameter), .init("‹# An empty›", .comment), .init("= ‹mean›(", .call),
            .init("f\"‹Average›", .string), .init("{‹average›:", .variable),
        ]),
        .javascript: ("app.js", [
            .init("‹// A tiny›", .comment), .init("‹const› TAX", .keyword), .init("= ‹0.2›", .number),
            .init("class ‹ShoppingList›", .definition), .init("‹constructor›(name)", .keyword),
            .init("constructor(‹name›)", .parameter), .init("‹add›(title", .definition),
            .init("add(‹title›", .parameter), .init("‹count› = 1)", .parameter), .init("new ‹Error›", .type),
            .init("Error(‹\"The price›", .string), .init("items.‹push›(", .call), .init("`${‹count›}", .variable),
            .init("‹=>› sum", .operator),
        ]),
        .typescript: ("loans.ts", [
            .init("‹// Loans›", .comment), .init("interface ‹Loan›", .definition), .init("title: ‹string›", .type),
            .init("‹MAX_DAYS› = 21", .number), .init("= ‹21›", .number), .init("function ‹isLate›", .definition),
            .init("(‹loan›: Loan", .parameter), .init("loan: ‹Loan›", .type), .init("‹isLate›({", .call),
            .init("title: ‹\"Maps\"›", .string), .init("‹return› loan", .keyword),
        ]),
        .tsx: ("Shelf.tsx", [
            .init("‹// One›", .comment), .init("type ‹Props›", .definition), .init("function ‹Shelf›", .definition),
            .init("<‹section› className", .tag), .init("‹className›=", .attribute), .init("=‹\"shelf\"›", .string),
            .init("{‹0›}", .number), .init("<‹Title› text", .tag), .init("</‹section›>", .tag),
            .init("‹return› (", .keyword),
        ]),
        .json: ("settings.json", [
            .init("‹\"name\"›:", .key), .init("\"name\": ‹\"weather-station\"›", .string),
            .init("‹true›", .number), .init("‹300›", .number), .init("‹null›", .number),
            .init("‹\\\"›normal", .escape), .init("\"name\"‹:›", .punctuation),
        ]),
        .yaml: ("config.yaml", [
            .init("‹# Settings›", .comment), .init("‹name›: town", .key), .init("name: ‹town-library›", .string),
            .init("version: ‹2›", .number), .init("debug: ‹false›", .number), .init("weekdays: ‹\"09›", .string),
            .init("‹code›: A1", .key), .init("name‹:›", .punctuation),
        ]),
        .toml: ("library.toml", [
            .init("‹# Settings›", .comment), .init("‹title› =", .key), .init("= ‹\"Town›", .string),
            .init("version = ‹2›", .number), .init("open = ‹true›", .number), .init("founded = ‹1987›", .number),
            .init("[‹loans›]", .definition), .init("‹\"fine per day\"›", .key), .init("[[‹shelves›]]", .definition),
        ]),
        .css: ("styles.css", [
            .init("‹/* A simple›", .comment), .init("‹--ink›: #", .key), .init("--ink: ‹#1f1f1f›", .number),
            .init("‹body› {", .tag), .init("‹margin›: 0", .key), .init("--gap: ‹16›px", .number),
            .init("--gap: 16‹px›", .number), .init("‹var›(--ink", .call), .init("‹\"Helvetica›", .string),
            .init(".‹card› {", .definition), .init("card:‹hover›", .attribute), .init("‹@media›", .keyword),
        ]),
        .html: ("index.html", [
            .init("‹<!DOCTYPE›", .keyword), .init("‹<!-- A page›", .comment), .init("<‹html› lang", .tag),
            .init("‹lang›=", .attribute), .init("lang=‹\"en\"›", .string), .init("‹&amp;›", .escape),
            .init("‹</›h1", .punctuation),
        ]),
        .latex: ("paper.tex", [
            .init("‹% A small›", .comment), .init("‹\\documentclass›", .tag), .init("\\textbf‹{›faster", .punctuation),
            .init("\\begin{‹equation›}", .attribute), .init("$‹g = 9.81›$", .string), .init("5‹\\%›", .escape),
        ]),
    ]

    private static func text(of file: String) throws -> String {
        let root = (0 ..< 5).reduce(URL(fileURLWithPath: #filePath)) { url, _ in url.deletingLastPathComponent() }
        return try String(contentsOf: root.appending(path: "Fixtures/code/\(file)"), encoding: .utf8)
    }

    /// Fails for a language added without colours.
    @Test(arguments: EditorLanguage.allCases.filter { $0 != .plainText && $0 != .markdown })
    func codeIsColouredByWhatItIs(language: EditorLanguage) throws {
        let sample = try #require(Self.samples[language], "\(language) has no colour sample")
        let text = try Self.text(of: sample.file)
        let engine = TextViewEngine(theme: .standard())
        engine.text = text
        engine.language = language
        let highlighter = try #require(engine.highlighter)
        let whole = NSRange(location: 0, length: (text as NSString).length)
        let captures = highlighter.styledCaptures(in: whole, text: text)
        for expectation in sample.expected {
            let location = try #require(expectation.location(in: text), "\(expectation.context) is missing")
            // Narrower captures come later and are drawn over wider ones.
            let drawn = captures.last { NSLocationInRange(location, $0.range) }?.style
            #expect(
                (drawn ?? .syntax(.variable)) == .syntax(expectation.role),
                "\(language) \(expectation.context): \(String(describing: drawn))"
            )
        }
    }
}
