import Foundation

public enum SessionStoreError: Error, Equatable {
    /// The session was written by a newer version of the app.
    case unsupportedFormat(version: Int)
    case unreadable(String)
}

/// The one place the session is read and written. Layout:
/// `<folder>/session.json` plus `<folder>/buffers/<id>.txt` (UTF-8) for each
/// tab with unsaved text. Every write is atomic, so an interrupted save leaves
/// the previous session intact.
public struct SessionStore: Sendable {
    public let folder: URL

    public init(folder: URL) {
        self.folder = folder
    }

    /// ~/Library/Application Support/<app name>/Session, or a temporary folder
    /// when the app runs as a test host, so tests never restore or overwrite
    /// the person's real tabs and unsaved text.
    public static func standard(
        appName: String,
        environment: [String: String] = ProcessInfo.processInfo.environment
    ) -> SessionStore {
        if environment["XCTestConfigurationFilePath"] != nil || environment["XCTestSessionIdentifier"] != nil {
            return SessionStore(
                folder: FileManager.default.temporaryDirectory
                    .appending(path: "Brud Text Test Session")
            )
        }
        let support = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
            ?? FileManager.default.temporaryDirectory
        return SessionStore(folder: support.appending(path: "\(appName)/Session"))
    }

    private var sessionFile: URL { folder.appending(path: "session.json") }
    public var buffersFolder: URL { folder.appending(path: "buffers") }

    private func bufferFile(for id: UUID) -> URL {
        buffersFolder.appending(path: "\(id.uuidString).txt")
    }

    /// Writes the session and the unsaved text of each tab that has some,
    /// then removes buffers no tab refers to any more.
    public func save(_ session: Session, unsavedTexts: [UUID: String]) throws {
        try FileManager.default.createDirectory(at: buffersFolder, withIntermediateDirectories: true)
        for document in session.documents where document.hasUnsavedText {
            guard let text = unsavedTexts[document.id] else { continue }
            try Data(text.utf8).write(to: bufferFile(for: document.id), options: .atomic)
        }
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        try encoder.encode(session).write(to: sessionFile, options: .atomic)
        try removeBuffers(except: Set(session.documents.filter(\.hasUnsavedText).map(\.id)))
    }

    /// Moves the whole session, buffers included, to a dated folder beside it
    /// and returns that folder. For a session that can't be read: the next
    /// save would overwrite it and remove its buffers.
    public func moveAside(date: Date = .now) throws -> URL {
        let backup = folder.deletingLastPathComponent()
            .appending(path: "\(folder.lastPathComponent) (unreadable, \(Self.timestamp(date)))")
        try FileManager.default.moveItem(at: folder, to: backup)
        return backup
    }

    /// Where drafts that can't be read are kept, beside the session folder.
    public var unreadableDraftsFolder: URL {
        folder.deletingLastPathComponent().appending(path: "Unreadable drafts")
    }

    /// Moves one tab's unsaved text to `unreadableDraftsFolder`. For a draft
    /// that can't be read; `title` names the file it was for.
    public func moveDraftAside(for id: UUID, title: String, date: Date = .now) throws {
        try FileManager.default.createDirectory(at: unreadableDraftsFolder, withIntermediateDirectories: true)
        let name = "\(title.prefix(DraftNaming.titleLength)) (\(Self.timestamp(date)), \(id.uuidString.prefix(8))).txt"
        try FileManager.default.moveItem(at: bufferFile(for: id), to: unreadableDraftsFolder.appending(path: name))
    }

    private static func timestamp(_ date: Date) -> String {
        date.formatted(
            Date.ISO8601FormatStyle(timeSeparator: .omitted, timeZone: .current)
                .year().month().day().dateTimeSeparator(.space).time(includingFractionalSeconds: false)
        )
    }

    /// The saved session, or nil when there is none.
    public func load() throws(SessionStoreError) -> Session? {
        let data: Data
        do {
            data = try Data(contentsOf: sessionFile)
        } catch CocoaError.fileReadNoSuchFile {
            return nil
        } catch {
            throw .unreadable(error.localizedDescription)
        }
        struct VersionOnly: Decodable { let formatVersion: Int }
        guard let version = try? JSONDecoder().decode(VersionOnly.self, from: data).formatVersion else {
            throw .unreadable("session.json is not a session file")
        }
        guard version <= Session.currentFormatVersion else { throw .unsupportedFormat(version: version) }
        do {
            // Format 1 lacks `folderPath`, which decodes as nil; saving
            // writes the current format.
            var session = try JSONDecoder().decode(Session.self, from: data)
            session.formatVersion = Session.currentFormatVersion
            return session
        } catch {
            throw .unreadable(String(describing: error))
        }
    }

    /// The unsaved text stored for a tab, or nil when there is none. Throws
    /// when it exists but can't be read, so it is never taken for no text.
    public func unsavedText(for id: UUID) throws(SessionStoreError) -> String? {
        try text(of: bufferFile(for: id))
    }

    private func text(of buffer: URL) throws(SessionStoreError) -> String? {
        let data: Data
        do {
            data = try Data(contentsOf: buffer)
        } catch CocoaError.fileReadNoSuchFile {
            return nil
        } catch {
            throw .unreadable(error.localizedDescription)
        }
        guard let text = String(data: data, encoding: .utf8) else {
            throw .unreadable("\(buffer.lastPathComponent) is not UTF-8")
        }
        return text
    }

    private func removeBuffers(except kept: Set<UUID>) throws {
        let files = (try? FileManager.default.contentsOfDirectory(at: buffersFolder, includingPropertiesForKeys: nil))
            ?? []
        for file in files {
            if let id = UUID(uuidString: file.deletingPathExtension().lastPathComponent), kept.contains(id) {
                continue
            }
            // One that can't be read may be the only copy of someone's text.
            guard (try? text(of: file)) != nil else { continue }
            try FileManager.default.removeItem(at: file)
        }
    }
}

private enum DraftNaming {
    /// Keeps the whole name inside the file system's 255-byte limit.
    static let titleLength = 40
}
