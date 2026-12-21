import AppKit
@testable import EditorKit
import Testing
import ThemeKit

struct TextStatisticsTests {
    @Test(arguments: [
        ("", 0, 0, 1),
        ("one", 1, 3, 1),
        ("two words\n", 2, 9, 2),
        ("a\r\nb\rc\n", 3, 3, 4),
        ("  spaced   out\t\twords  ", 3, 23, 1),
        ("café 👋🏽 done", 3, 11, 1),
    ])
    func counts(text: String, words: Int, characters: Int, lines: Int) {
        let statistics = TextStatistics(counting: text)
        #expect(statistics.words == words)
        #expect(statistics.characters == characters)
        #expect(statistics.lines == lines)
    }
}

@MainActor
struct TypingOptionsTests {
    @Test func nothingRewritesTextByDefault() {
        let engine = TextViewEngine(theme: .standard())
        #expect(!engine.textView.isAutomaticQuoteSubstitutionEnabled)
        #expect(!engine.textView.isAutomaticDashSubstitutionEnabled)
        #expect(!engine.textView.isAutomaticTextReplacementEnabled)
        #expect(!engine.textView.isAutomaticSpellingCorrectionEnabled)
    }

    @Test func spellingIsCheckedInProseOnly() {
        let engine = TextViewEngine(theme: .standard())
        engine.language = .markdown
        #expect(engine.typingAids.checksSpelling)
        engine.language = .python
        #expect(!engine.typingAids.checksSpelling)
        engine.language = .plainText
        #expect(engine.typingAids.checksSpelling)
        engine.typingOptions.checksSpelling = false
        #expect(!engine.typingAids.checksSpelling)
    }

    @Test func optionsReachTheTextView() {
        let engine = TextViewEngine(theme: .standard())
        engine.typingOptions = TypingOptions(smartQuotes: true, smartDashes: true, textReplacement: true)
        #expect(engine.textView.isAutomaticQuoteSubstitutionEnabled)
        #expect(engine.textView.isAutomaticDashSubstitutionEnabled)
        #expect(engine.textView.isAutomaticTextReplacementEnabled)
    }

    @Test func aLookOnlyViewNeverChecksSpelling() {
        let engine = TextViewEngine(theme: .standard())
        engine.language = .markdown
        engine.isEditable = false
        #expect(!engine.typingAids.checksSpelling)
    }

    @Test func lineAndColumnAreOneBased() {
        let engine = TextViewEngine(theme: .standard())
        engine.text = "ab\ncde\n"
        #expect(engine.lineAndColumn(at: 0) == (1, 1))
        #expect(engine.lineAndColumn(at: 5) == (2, 3))
        #expect(engine.lineAndColumn(at: 7) == (3, 1))
    }
}

@MainActor
struct InvisiblesTests {
    @Test func marksAreDrawnOnlyWhenAskedFor() throws {
        let engine = TextViewEngine(theme: .standard())
        let window = NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: 400, height: 200),
            styleMask: [.titled],
            backing: .buffered,
            defer: false
        )
        window.contentView = engine.view
        engine.text = "a\tb  c\n"
        engine.view.layoutSubtreeIfNeeded()
        func render() throws -> Data {
            let view = engine.textView
            let bitmap = try #require(view.bitmapImageRepForCachingDisplay(in: view.bounds))
            view.cacheDisplay(in: view.bounds, to: bitmap)
            return try #require(bitmap.tiffRepresentation)
        }
        let plain = try render()
        engine.showsInvisibles = true
        let marked = try render()
        #expect(plain != marked)
        engine.showsInvisibles = false
        #expect(try render() == plain)
    }
}
