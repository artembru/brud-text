import AppKit
@testable import Brud_Text
import Testing
@testable import WorkspaceKit

/// Every type is declared and nothing is ever changed for real.
@MainActor
private final class NoDefaults: DefaultAppSystem {
    func type(ofExtension fileExtension: String) -> FileType? {
        FileType(identifier: "test.\(fileExtension)", supertypes: ["public.text"], isDynamic: false)
    }

    func defaultApp(for typeIdentifier: String) -> String? { typeIdentifier == "test.md" ? "me" : "other" }
    func requestDefault(for _: String) async throws {}
}

@MainActor
struct DefaultAppWindowTests {
    @Test func theWindowSaysHowManyConfirmationsToExpect() throws {
        let controller = DefaultAppWindowController(changes: DefaultAppChanges(system: NoDefaults(), bundleID: "me"))
        let content = try #require(controller.window?.contentView)
        #expect(labels(in: content).contains { $0.contains("32 times") })
        #expect(labels(in: content).contains { $0.contains("Change All") })
        #expect(content.fittingSize.height < 700)
    }

    @Test func theResultNamesWhatDidNotChange() {
        var outcome = DefaultAppChanges.Outcome()
        outcome.changed = ["CSS", "JSON"]
        outcome.unchanged = ["XML"]
        outcome.notAsked = ["Swift"]
        #expect(DefaultAppWindowController.summary(of: outcome)
            == "Changed: 2.\nNot changed: XML.\nNot asked: Swift.")
    }

    private func labels(in view: NSView) -> [String] {
        ((view as? NSTextField).map { [$0.stringValue] } ?? []) + view.subviews.flatMap(labels)
    }
}
