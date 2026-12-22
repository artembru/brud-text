import Foundation
import Testing
@testable import WorkspaceKit

/// Stands in for macOS and records what would have been done.
private final class FakeSystem: DiskImageSystem, @unchecked Sendable {
    var images: [AttachedImage] = []
    var builds: [String: AppBuild] = [:]
    var written: [String: Date] = [:]
    var refusesEject = false
    var refusesTrash = false
    var refusesAccess = false
    private(set) var filesLookedAt = 0
    private(set) var actions: [String] = []

    func attachedImages() -> [AttachedImage] { images }
    func build(ofAppAt url: URL) -> AppBuild? { builds[url.path] }
    func lastWritten(regularFileAt url: URL) throws -> Date? {
        filesLookedAt += 1
        if refusesAccess { throw CocoaError(.fileReadNoPermission) }
        return written[url.path]
    }

    func eject(_ volume: URL) async throws {
        actions.append("eject \(volume.path)")
        if refusesEject { throw CocoaError(.fileWriteUnknown) }
    }

    func moveToTrash(_ file: URL) throws {
        actions.append("trash \(file.path)")
        if refusesTrash { throw CocoaError(.fileWriteNoPermission) }
    }
}

struct InstallerCleanupTests {
    private static let attached = Date(timeIntervalSince1970: 1000)
    private static let before = attached.addingTimeInterval(-60)
    private static let dmg = "/Users/me/Downloads/Brud-Text-1.0.0.dmg"
    private let system = FakeSystem()

    private static func build(
        id: String = "com.brudastov.brudtext", version: String = "1.0.0", number: String = "7", hash: UInt8 = 1
    ) -> AppBuild {
        AppBuild(bundleID: id, version: version, build: number, codeHash: Data([hash]))
    }

    /// The usual case: installed in /Applications, its image still mounted.
    init() {
        system.builds["/Applications/Brud Text.app"] = Self.build()
        mount(Self.dmg, at: "/Volumes/Brud Text 1.0.0")
    }

    private func mount(_ file: String, at volume: String, build: AppBuild = build(), attached: Date? = attached) {
        let mounted = AttachedImage.Volume(url: URL(fileURLWithPath: volume), attached: attached)
        system.images.append(AttachedImage(file: URL(fileURLWithPath: file), volumes: [mounted]))
        system.builds["\(volume)/Brud Text.app"] = build
        system.written[file] = Self.before
    }

    private func cleanup(app: String = "/Applications/Brud Text.app") -> InstallerCleanup {
        InstallerCleanup(app: URL(fileURLWithPath: app), home: URL(fileURLWithPath: "/Users/me"), system: system)
    }

    @Test func theMountedImageOfThisBuildIsFound() throws {
        let image = try #require(try cleanup().findImage())
        #expect(image.file.path == Self.dmg)
        #expect(image.volume.path == "/Volumes/Brud Text 1.0.0")
    }

    @Test func theApplicationsFolderInTheHomeFolderCounts() throws {
        system.builds["/Users/me/Applications/Brud Text.app"] = Self.build()
        #expect(try cleanup(app: "/Users/me/Applications/Brud Text.app").findImage() != nil)
    }

    @Test(arguments: ["/Volumes/Brud Text 1.0.0", "/Users/me/Downloads", "/Users/other/Applications"])
    func anAppRunningElsewhereFindsNothing(folder: String) throws {
        system.builds["\(folder)/Brud Text.app"] = Self.build()
        #expect(try cleanup(app: "\(folder)/Brud Text.app").findImage() == nil)
    }

    @Test(arguments: [
        build(id: "com.example.other"), build(version: "1.0.1"), build(number: "8"), build(hash: 2),
    ])
    func anyDifferenceInTheBuildFindsNothing(other: AppBuild) throws {
        system.images = []
        mount(Self.dmg, at: "/Volumes/Brud Text 1.0.0", build: other)
        #expect(try cleanup().findImage() == nil)
    }

    @Test func anEjectedImageFindsNothing() throws {
        system.images = []
        #expect(try cleanup().findImage() == nil)
    }

    @Test func twoMatchingImagesFindNothing() throws {
        mount("/Users/me/Desktop/copy.dmg", at: "/Volumes/Brud Text 1.0.0 1")
        #expect(try cleanup().findImage() == nil)
    }

    @Test func anotherMountedImageDoesNotGetInTheWay() throws {
        mount("/Users/me/Downloads/old.dmg", at: "/Volumes/Brud Text 0.9.0", build: Self.build(version: "0.9.0"))
        #expect(try cleanup().findImage()?.file.path == Self.dmg)
    }

    @Test func onlyADmgCounts() throws {
        system.images = []
        mount("/Users/me/Downloads/Brud-Text.sparseimage", at: "/Volumes/Brud Text 1.0.0")
        #expect(try cleanup().findImage() == nil)
    }

    /// Looking would make macOS ask for access to Downloads at launch.
    @Test func findingTheImageDoesNotTouchItsFile() throws {
        #expect(try cleanup().findImage() != nil)
        #expect(system.filesLookedAt == 0)
    }

    @Test func aLinkOrAMissingFileIsLeftAlone() async throws {
        let image = try #require(try cleanup().findImage())
        system.written = [:]
        await #expect(throws: InstallerCleanupError.changed) { try await cleanup().moveToTrash(image) }
        #expect(system.actions.isEmpty)
    }

    @Test func refusedAccessLeavesTheImageMounted() async throws {
        let image = try #require(try cleanup().findImage())
        system.refusesAccess = true
        await #expect(throws: InstallerCleanupError.notMoved) { try await cleanup().moveToTrash(image) }
        #expect(system.actions.isEmpty)
    }

    @Test func anUnknownAttachTimeFindsNothing() throws {
        system.images = []
        mount(Self.dmg, at: "/Volumes/Brud Text 1.0.0", attached: nil)
        #expect(try cleanup().findImage() == nil)
    }

    @Test func movingToTheTrashEjectsFirst() async throws {
        let image = try #require(try cleanup().findImage())
        try await cleanup().moveToTrash(image)
        #expect(system.actions == ["eject /Volumes/Brud Text 1.0.0", "trash \(Self.dmg)"])
    }

    @Test func aRefusedEjectLeavesTheFile() async throws {
        let image = try #require(try cleanup().findImage())
        system.refusesEject = true
        await #expect(throws: InstallerCleanupError.notEjected) { try await cleanup().moveToTrash(image) }
        #expect(system.actions == ["eject /Volumes/Brud Text 1.0.0"])
    }

    @Test func aRefusedMoveIsReported() async throws {
        let image = try #require(try cleanup().findImage())
        system.refusesTrash = true
        await #expect(throws: InstallerCleanupError.notMoved) { try await cleanup().moveToTrash(image) }
    }

    @Test func aFileReplacedAfterMountingIsLeftAlone() async throws {
        let image = try #require(try cleanup().findImage())
        system.written[Self.dmg] = Self.attached.addingTimeInterval(1)
        await #expect(throws: InstallerCleanupError.changed) { try await cleanup().moveToTrash(image) }
        #expect(system.actions.isEmpty)
    }
}

struct DiskImageListTests {
    @Test func filesVolumesAndAttachTimesAreRead() throws {
        let answer = Data("""
        <?xml version="1.0" encoding="UTF-8"?>
        <plist version="1.0"><dict><key>images</key><array>
          <dict><key>image-path</key><string>/tmp/a b.dmg</string><key>system-entities</key><array>
            <dict><key>dev-entry</key><string>/dev/disk4</string></dict>
            <dict><key>dev-entry</key><string>/dev/disk4s1</string>
              <key>mount-point</key><string>/Volumes/A B</string></dict>
          </array></dict>
          <dict><key>image-type</key><string>no path</string></dict>
        </array></dict></plist>
        """.utf8)
        let date = Date(timeIntervalSince1970: 5)
        let images = try MacDiskImageSystem.images(inAnswer: answer) { $0 == "/dev/disk4s1" ? date : nil }
        #expect(images.count == 1)
        #expect(images.first?.file.path == "/tmp/a b.dmg")
        #expect(images.first?.volumes.map(\.url.path) == ["/Volumes/A B"])
        #expect(images.first?.volumes.first?.attached == date)
    }

    @Test func aLinkIsNotARegularFile() throws {
        let folder = FileManager.default.temporaryDirectory.appending(path: "brud-dmg-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: folder) }
        let file = folder.appending(path: "a.dmg")
        let link = folder.appending(path: "b.dmg")
        try Data("x".utf8).write(to: file)
        try FileManager.default.createSymbolicLink(at: link, withDestinationURL: file)
        #expect(try MacDiskImageSystem().lastWritten(regularFileAt: file) != nil)
        #expect(try MacDiskImageSystem().lastWritten(regularFileAt: link) == nil)
        #expect(try MacDiskImageSystem().lastWritten(regularFileAt: folder) == nil)
    }

    @Test func aSignedAppIsIdentified() throws {
        let finder = URL(fileURLWithPath: "/System/Library/CoreServices/Finder.app")
        let build = try #require(MacDiskImageSystem().build(ofAppAt: finder))
        #expect(build.bundleID == "com.apple.finder")
        #expect(!build.codeHash.isEmpty)
        #expect(MacDiskImageSystem().build(ofAppAt: URL(fileURLWithPath: "/nowhere/Finder.app")) == nil)
    }
}
