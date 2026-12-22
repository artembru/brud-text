import Foundation
import Security

/// What identifies one build of an app. The code hash alone would do; the rest
/// keeps a mismatch from ever depending on a single value.
struct AppBuild: Equatable {
    let bundleID: String
    let version: String
    let build: String
    let codeHash: Data
}

struct AttachedImage: Equatable {
    struct Volume: Equatable {
        let url: URL
        /// When the image was attached; nil when macOS doesn't say.
        let attached: Date?
    }

    let file: URL
    let volumes: [Volume]
}

/// The system calls behind `InstallerCleanup`, so its rules can be tested
/// without mounting or trashing anything.
protocol DiskImageSystem: Sendable {
    func attachedImages() throws -> [AttachedImage]
    func build(ofAppAt url: URL) -> AppBuild?
    /// When the file was created or last changed, whichever is later; nil for
    /// anything but a regular file (a link, a folder, a missing file). Throws
    /// when macOS refuses access.
    func lastWritten(regularFileAt url: URL) throws -> Date?
    func eject(_ volume: URL) async throws
    func moveToTrash(_ file: URL) throws
}

struct MacDiskImageSystem: DiskImageSystem {
    func attachedImages() throws -> [AttachedImage] {
        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/usr/bin/hdiutil")
        process.arguments = ["info", "-plist"]
        let output = Pipe()
        process.standardOutput = output
        process.standardError = FileHandle.nullDevice
        try process.run()
        let answer = output.fileHandleForReading.readDataToEndOfFile()
        process.waitUntilExit()
        return try Self.images(inAnswer: answer) { device in
            // The device appears when the image is attached.
            try? FileManager.default.attributesOfItem(atPath: device)[.modificationDate] as? Date
        }
    }

    /// Reads the answer of `hdiutil info -plist`.
    static func images(inAnswer answer: Data, attachDate: (String) -> Date?) throws -> [AttachedImage] {
        try PropertyListDecoder().decode(ImageList.self, from: answer).images.compactMap { image in
            guard let path = image.path else { return nil }
            let volumes = (image.entities ?? []).compactMap { entity in
                entity.mountPoint.map { mountPoint in
                    AttachedImage.Volume(
                        url: URL(fileURLWithPath: mountPoint, isDirectory: true),
                        attached: entity.device.flatMap(attachDate)
                    )
                }
            }
            return AttachedImage(file: URL(fileURLWithPath: path), volumes: volumes)
        }
    }

    func build(ofAppAt url: URL) -> AppBuild? {
        var code: SecStaticCode?
        var information: CFDictionary?
        guard SecStaticCodeCreateWithPath(url as CFURL, [], &code) == errSecSuccess, let code,
              SecCodeCopySigningInformation(code, [], &information) == errSecSuccess,
              let signature = information as? [String: Any],
              let codeHash = signature[kSecCodeInfoUnique as String] as? Data,
              let bundleID = signature[kSecCodeInfoIdentifier as String] as? String,
              let info = signature[kSecCodeInfoPList as String] as? [String: Any],
              info["CFBundleIdentifier"] as? String == bundleID,
              let version = info["CFBundleShortVersionString"] as? String,
              let build = info["CFBundleVersion"] as? String
        else { return nil }
        return AppBuild(bundleID: bundleID, version: version, build: build, codeHash: codeHash)
    }

    func lastWritten(regularFileAt url: URL) throws -> Date? {
        let attributes: [FileAttributeKey: Any]
        do {
            attributes = try FileManager.default.attributesOfItem(atPath: url.path)
        } catch CocoaError.fileReadNoSuchFile {
            return nil
        }
        guard attributes[.type] as? FileAttributeType == .typeRegular,
              let created = attributes[.creationDate] as? Date,
              let modified = attributes[.modificationDate] as? Date
        else { return nil }
        return max(created, modified)
    }

    func eject(_ volume: URL) async throws {
        try await FileManager.default.unmountVolume(at: volume, options: [.allPartitionsAndEjectDisk, .withoutUI])
    }

    func moveToTrash(_ file: URL) throws {
        // Renames the file when the Trash already has one with its name.
        try FileManager.default.trashItem(at: file, resultingItemURL: nil)
    }
}

/// The part of `hdiutil info -plist` that is read.
private struct ImageList: Decodable {
    let images: [ListedImage]
}

private struct ListedImage: Decodable {
    let path: String?
    let entities: [ListedEntity]?

    enum CodingKeys: String, CodingKey {
        case path = "image-path"
        case entities = "system-entities"
    }
}

private struct ListedEntity: Decodable {
    let device: String?
    let mountPoint: String?

    enum CodingKeys: String, CodingKey {
        case device = "dev-entry"
        case mountPoint = "mount-point"
    }
}
