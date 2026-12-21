import Foundation
@testable import MarkdownKit
import Testing

struct SlashCommandTests {
    @Test func filterMatchesTitlesAndKeywords() {
        #expect(SlashCommand.matching("").count == SlashCommand.all.count)
        #expect(SlashCommand.matching("tab").map(\.title) == ["Table"])
        #expect(SlashCommand.matching("todo").map(\.title) == ["Task"])
        #expect(SlashCommand.matching("h2").map(\.title) == ["Heading 2"])
        #expect(SlashCommand.matching("zzz").isEmpty)
    }

    @Test func snippetsPlaceTheCursorWhereTypingContinues() throws {
        let code = try #require(SlashCommand.all.first { $0.title == "Code block" }).insertion()
        #expect(code.text == "```\n\n```")
        #expect((code.text as NSString).substring(to: code.cursor) == "```\n")
        let link = try #require(SlashCommand.all.first { $0.title == "Link" }).insertion()
        #expect((link.text as NSString).substring(to: link.cursor) == "[")
    }

    @Test func dateIsTodayInISOFormat() throws {
        let date = try #require(Calendar(identifier: .gregorian).date(from: DateComponents(
            timeZone: .current, year: 2026, month: 12, day: 21, hour: 12
        )))
        let insertion = try #require(SlashCommand.all.first { $0.title == "Date" }).insertion(today: date)
        #expect(insertion.text == "2026-12-21")
        #expect(insertion.cursor == 10)
    }
}
