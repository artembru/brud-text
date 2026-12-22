import AppKit
@testable import Brud_Text
import Testing
import WorkspaceKit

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

@MainActor
struct InstallerCleanupOfferTests {
    private func mayAsk(
        environment: [String: String] = [:], isDevelopment: Bool = false, asked: String = ""
    ) -> Bool {
        var settings = AppSettings()
        settings.installerCleanupAskedBuild = asked
        return InstallerCleanupController.mayAsk(
            environment: environment, isDevelopment: isDevelopment, build: "1.0.0 (7)", settings: settings
        )
    }

    @Test func eachBuildAsksOnce() {
        #expect(mayAsk())
        #expect(mayAsk(asked: "1.0.0 (6)"))
        #expect(!mayAsk(asked: "1.0.0 (7)"))
    }

    @Test func runsAndDevelopmentBuildsNeverAsk() {
        #expect(!mayAsk(environment: ["XCTestConfigurationFilePath": "/tmp/x"]))
        #expect(!mayAsk(isDevelopment: true))
    }
}
