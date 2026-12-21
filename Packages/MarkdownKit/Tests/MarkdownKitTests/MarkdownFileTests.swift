@testable import MarkdownKit
import Testing

struct MarkdownFileTests {
    @Test func recognisesMarkdownExtensionsIgnoringCase() {
        #expect(MarkdownFile.isMarkdown(fileExtension: "md"))
        #expect(MarkdownFile.isMarkdown(fileExtension: "MARKDOWN"))
        #expect(!MarkdownFile.isMarkdown(fileExtension: "txt"))
    }
}
