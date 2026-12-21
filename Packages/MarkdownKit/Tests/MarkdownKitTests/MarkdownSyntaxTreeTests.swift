import Foundation
@testable import MarkdownKit
import Testing

@MainActor
struct MarkdownSyntaxTreeTests {
    private func captures(_ text: String) throws -> [String: [String]] {
        let tree = try MarkdownSyntaxTree()
        tree.load(text)
        let all = tree.captures(.richElements, in: NSRange(location: 0, length: (text as NSString).length), text: text)
        return Dictionary(grouping: all, by: \.name).mapValues { group in
            group.map { (text as NSString).substring(with: NSRange(location: $0.location, length: $0.length)) }
        }
    }

    @Test func headingsAndTheirMarkers() throws {
        let found = try captures("## Title\n")
        #expect(found["heading.2"] == ["## Title\n"] || found["heading.2"] == ["## Title"])
        #expect(found["heading.marker"] == ["##"])
    }

    @Test func inlineElementsAndDelimiters() throws {
        let found = try captures("Some *it* and **bold** and `code` and [link](https://example.com).\n")
        #expect(found["emphasis"] == ["*it*"])
        #expect(found["strong"]?.contains("**bold**") == true)
        #expect(found["code"] == ["`code`"])
        #expect(found["link.text"] == ["link"])
        #expect(found["inline.marker"]?.contains("https://example.com") == true)
        #expect(found["inline.marker"]?.contains("`") == true)
    }

    @Test func blocksAreFound() throws {
        let found = try captures("> quote\n\n- [ ] task\n\n```\ncode\n```\n")
        #expect(found["quote.marker"] == ["> "]) // the grammar includes the space after ">"
        #expect(found["task.unchecked"] == ["[ ]"])
        #expect(found["codeblock.fence"]?.count == 2)
    }
}

@MainActor
struct MarkdownQueriesCacheTests {
    @Test func everyTreeSharesOneCompiledQuerySet() throws {
        let first = try MarkdownQueries.shared()
        _ = try MarkdownSyntaxTree()
        let second = try MarkdownQueries.shared()
        #expect(first.blockNodes === second.blockNodes)
        #expect(first.inlineQueries[.highlights] === second.inlineQueries[.highlights])
    }
}
