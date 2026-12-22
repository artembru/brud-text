import Foundation
import Testing
@testable import WorkspaceKit

private let brud = "com.brudastov.brudtext"

@MainActor
private final class FakeDefaults: DefaultAppSystem {
    var types: [String: FileType] = [:]
    var apps: [String: String] = [:]
    var declined: Set<String> = []
    var failing: Set<String> = []
    var followers: [String: String] = [:]
    var onRequest: () -> Void = {}
    private(set) var requests: [String] = []

    /// By default every extension has its own text type, opened by another app.
    func type(ofExtension fileExtension: String) -> FileType? {
        types[fileExtension] ?? text("test.\(fileExtension)")
    }

    func text(_ identifier: String, _ supertypes: Set<String> = [], isDynamic: Bool = false) -> FileType {
        FileType(identifier: identifier, supertypes: supertypes.union(["public.text"]), isDynamic: isDynamic)
    }

    func defaultApp(for typeIdentifier: String) -> String? { apps[typeIdentifier] ?? "com.example.other" }

    func requestDefault(for typeIdentifier: String) async throws {
        requests.append(typeIdentifier)
        onRequest()
        if failing.contains(typeIdentifier) { throw CocoaError(.fileWriteUnknown) }
        guard !declined.contains(typeIdentifier) else { return }
        apps[typeIdentifier] = brud
        if let follower = followers[typeIdentifier] { apps[follower] = brud }
    }
}

@MainActor
struct DefaultAppChangesTests {
    private let system = FakeDefaults()
    private var changes: DefaultAppChanges {
        DefaultAppChanges(system: system, bundleID: brud, readBackDelay: .zero)
    }

    private func names(_ group: FormatGroup) -> [String] {
        changes.pending(in: group).map(\.format.name)
    }

    @Test func everyFormatIsInOneGroupOnly() {
        let extensions = FormatGroup.allCases.flatMap(\.formats).map(\.fileExtension)
        #expect(Set(extensions).count == extensions.count)
        #expect(extensions.count == 33)
    }

    @Test(arguments: ["html", "htm", "svg", "ts", "csv", "tsv", "rtf", "plist", "command", "tool"])
    func leftOutExtensionsAreNotListed(fileExtension: String) {
        #expect(!FormatGroup.allCases.flatMap(\.formats).contains { $0.fileExtension == fileExtension })
    }

    @Test(arguments: [
        "public.html", "public.svg-image", "public.comma-separated-values-text", "public.tab-separated-values-text",
        "public.rtf", "com.apple.property-list", "com.apple.terminal.shell-script", "public.text",
        "public.source-code", "public.data",
    ])
    func aFormatThatResolvesToALeftOutTypeIsSkipped(identifier: String) {
        system.types["sh"] = system.text(identifier)
        #expect(!names(.code).contains("Shell"))
        // Setting plain text itself must not depend on what its children are.
        system.types["sh"] = system.text("test.child", [identifier])
        #expect(names(.code).contains("Shell") == !FileType.leftOut.contains(identifier))
    }

    @Test func videoUnknownAndDynamicTypesAreSkipped() {
        system.types["tsx"] = FileType(
            identifier: "public.mpeg-2-transport-stream", supertypes: ["public.audiovisual-content"], isDynamic: false
        )
        system.types["py"] = system.text("dyn.abc", isDynamic: true)
        #expect(!names(.code).contains("TSX"))
        #expect(!names(.code).contains("Python"))
        #expect(names(.code).contains("Swift"))
    }

    @Test func formatsAlreadyOpenedAreSkippedWhateverTheLetterCase() {
        system.apps["test.md"] = "com.Brudastov.BrudText"
        #expect(names(.text) == ["Plain text", "Logs"])
    }

    @Test func formatsSharingATypeAskOnce() {
        system.types["bash"] = system.text("test.sh")
        #expect(names(.code).contains("Shell"))
        #expect(!names(.code).contains("Bash"))
    }

    @Test func declinedAndFailedAreReportedAndTheRestGoesOn() async {
        system.declined = ["test.json"]
        system.failing = ["test.yaml"]
        let changes = changes
        var steps: [Int] = []
        let outcome = await changes.run(changes.pending(in: .data)) { index, _ in steps.append(index) }
        #expect(outcome.changed == ["TOML", "XML", "INI"])
        #expect(outcome.unchanged == ["JSON", "YAML"])
        #expect(outcome.notAsked.isEmpty && outcome.alsoAffected.isEmpty)
        #expect(steps == [0, 1, 2, 3, 4])
    }

    @Test func cancellingKeepsWhatWasDoneAndAsksNoMore() async {
        let changes = changes
        system.onRequest = { if system.requests.count == 2 { changes.cancel() } }
        let outcome = await changes.run(changes.pending(in: .data)) { _, _ in }
        #expect(outcome.changed == ["JSON", "YAML"])
        #expect(outcome.notAsked == ["TOML", "XML", "INI"])
        #expect(system.requests == ["test.json", "test.yaml"])
    }

    @Test func aTypeCoveredByAnEarlierChangeIsNotAskedAgain() async {
        system.followers["test.sh"] = "test.bash"
        let changes = changes
        let outcome = await changes.run(changes.pending(in: .code)) { _, _ in }
        #expect(outcome.changed.contains("Bash"))
        #expect(!system.requests.contains("test.bash"))
    }

    @Test func aLeftOutTypeThatMovedIsReported() async {
        system.followers["test.txt"] = "public.comma-separated-values-text"
        let changes = changes
        let outcome = await changes.run(changes.pending(in: .text)) { _, _ in }
        #expect(outcome.alsoAffected == ["public.comma-separated-values-text"])
    }
}
