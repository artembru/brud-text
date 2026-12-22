import Foundation

/// A disk image Brud Text was installed from: its file and where it is mounted.
public struct InstallerImage: Equatable, Sendable {
    public let file: URL
    public let volume: URL
    let attached: Date
}

public enum InstallerCleanupError: Error, Equatable {
    /// The image is not mounted any more, or its file changed since it was found.
    case changed
    /// macOS refused to eject the volume; the file was not touched.
    case notEjected
    /// macOS didn't let the app reach or move the file.
    case notMoved
}

/// Finds the disk image the running app was installed from and moves it to
/// the Trash. Being wrong would throw away someone's file, so an image counts
/// only when everything matches, and only when it is still mounted.
public struct InstallerCleanup: Sendable {
    /// `scripts/install.sh` opens the app with this argument (set to YES): that
    /// copy came from the zip, so a mounted disk image is not its installer.
    public static let installScriptArgument = "BrudInstalledByScript"

    private let app: URL
    private let home: URL
    private let system: any DiskImageSystem

    public init(app: URL, home: URL = FileManager.default.homeDirectoryForCurrentUser) {
        self.init(app: app, home: home, system: MacDiskImageSystem())
    }

    init(app: URL, home: URL, system: any DiskImageSystem) {
        self.app = app.standardizedFileURL
        self.home = home
        self.system = system
    }

    /// The mounted image holding this very build, or nil when there is none,
    /// more than one, or any doubt. The file itself is not looked at yet: in
    /// Downloads, that alone makes macOS ask for access before anyone has
    /// agreed to anything.
    public func findImage() throws -> InstallerImage? {
        guard isInstalled, let running = system.build(ofAppAt: app) else { return nil }
        // Volumes of other kinds are never looked into: macOS may ask the
        // person before an app reads an external or network disk.
        let matches = try system.attachedImages()
            .filter { $0.file.pathExtension.lowercased() == "dmg" }
            .flatMap { image in image.volumes.map { (image, $0) } }
            .filter { _, volume in
                system.build(ofAppAt: volume.url.appending(path: app.lastPathComponent)) == running
            }
        guard matches.count == 1, let (image, volume) = matches.first, let attached = volume.attached
        else { return nil }
        return InstallerImage(file: image.file, volume: volume.url, attached: attached)
    }

    /// Ejects the image, never by force, then moves its file to the Trash.
    public func moveToTrash(_ image: InstallerImage) async throws(InstallerCleanupError) {
        // It may have been ejected or replaced while the question was open.
        guard (try? findImage()) == image else { throw .changed }
        let lastWritten: Date?
        do {
            lastWritten = try system.lastWritten(regularFileAt: image.file)
        } catch {
            NSLog("Brud Text: could not look at the installer: %@", "\(error)")
            throw .notMoved
        }
        // A later file at the same path is another download, not this image.
        guard let lastWritten, lastWritten <= image.attached else { throw .changed }
        do {
            try await system.eject(image.volume)
        } catch {
            NSLog("Brud Text: could not eject the installer: %@", "\(error)")
            throw .notEjected
        }
        do {
            try system.moveToTrash(image.file)
        } catch {
            NSLog("Brud Text: could not move the installer to the Trash: %@", "\(error)")
            throw .notMoved
        }
    }

    /// Whether the app runs from an Applications folder, not from the image.
    private var isInstalled: Bool {
        let folder = app.deletingLastPathComponent().path
        return folder == "/Applications" || folder == home.appending(path: "Applications").standardizedFileURL.path
    }
}
