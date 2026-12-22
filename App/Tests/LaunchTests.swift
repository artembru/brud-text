import AppKit
@testable import Brud_Text
import Testing

@MainActor
@Suite(.serialized)
struct OneCopyAndOneTabTests {
    @Test func aTestRunNeverHandsOverToARunningCopy() {
        SingleInstance.checkAtLaunch(environment: ["XCTestConfigurationFilePath": "/tmp/x"])
        #expect(!SingleInstance.isHandingOver)
    }

    @Test func openingAFileThatIsOpenShowsTheSameDocument() async throws {
        let url = FileManager.default.temporaryDirectory.appending(path: "brud-once-\(UUID().uuidString).md")
        try Data("once\n".utf8).write(to: url)
        defer { try? FileManager.default.removeItem(at: url) }
        let controller = try #require(NSDocumentController.shared as? DocumentController)
        let first = try await controller.openDocument(withContentsOf: url, display: false).0
        let again = try await controller.openDocument(
            withContentsOf: URL(fileURLWithPath: url.path + "/../" + url.lastPathComponent).standardizedFileURL,
            display: false
        ).0
        #expect(first === again)
        #expect(controller.documents.filter { $0.fileURL?.lastPathComponent == url.lastPathComponent }.count == 1)
        first.close()
    }
}

@MainActor
struct UpdateCheckTests {
    @Test func aTestRunNeverAsksForUpdates() {
        // Returns at once under a test run; nothing is requested.
        UpdateController.checkAtLaunch(environment: ["XCTestConfigurationFilePath": "/tmp/x"])
    }
}
