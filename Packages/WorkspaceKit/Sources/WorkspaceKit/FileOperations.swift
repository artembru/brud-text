import Foundation

public enum FileOperationError: Error, Equatable, LocalizedError {
    case invalidName(String)
    case alreadyExists(String)
    case failed(String)

    public var errorDescription: String? {
        switch self {
        case let .invalidName(name):
            String(localized: "“\(name)” can’t be used as a name. Names can’t be empty or contain “/” or “:”.")
        case let .alreadyExists(name):
            String(localized: "An item named “\(name)” already exists here. Choose another name.")
        case let .failed(name):
            String(localized: "“\(name)” couldn’t be changed. Check that you have permission to change this folder.")
        }
    }
}

/// The sidebar's file actions. Nothing is deleted: removing an item moves
/// it to the Trash, where it can be put back.
public enum FileOperations {
    /// A new empty Markdown note, named "Untitled.md" or "Untitled 2.md"…
    public static func createFile(in folder: URL) throws(FileOperationError) -> URL {
        let url = uniqueURL(in: folder, base: String(localized: "Untitled"), pathExtension: "md")
        guard FileManager.default.createFile(atPath: url.path, contents: Data()) else {
            throw .failed(url.lastPathComponent)
        }
        return url
    }

    public static func createFolder(in folder: URL) throws(FileOperationError) -> URL {
        let url = uniqueURL(in: folder, base: String(localized: "New Folder"), pathExtension: "")
        do {
            try FileManager.default.createDirectory(at: url, withIntermediateDirectories: false)
        } catch {
            throw .failed(url.lastPathComponent)
        }
        return url
    }

    /// Renames in place; a name that differs only in case is allowed.
    public static func rename(_ url: URL, to name: String) throws(FileOperationError) -> URL {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard isValidName(trimmed) else { throw .invalidName(name) }
        let target = url.deletingLastPathComponent().appending(path: trimmed)
        if target.lastPathComponent == url.lastPathComponent { return url }
        let sameItemOtherCase = target.lastPathComponent.lowercased() == url.lastPathComponent.lowercased()
        if FileManager.default.fileExists(atPath: target.path), !sameItemOtherCase {
            throw .alreadyExists(trimmed)
        }
        do {
            try FileManager.default.moveItem(at: url, to: target)
        } catch {
            throw .failed(url.lastPathComponent)
        }
        return target
    }

    /// Moves to the Trash; returns where it went.
    @discardableResult
    public static func moveToTrash(_ url: URL) throws(FileOperationError) -> URL? {
        var trashed: NSURL?
        do {
            try FileManager.default.trashItem(at: url, resultingItemURL: &trashed)
        } catch {
            throw .failed(url.lastPathComponent)
        }
        return trashed as URL?
    }

    static func isValidName(_ name: String) -> Bool {
        !name.isEmpty && name != "." && name != ".." && !name.contains("/") && !name.contains(":")
    }

    static func uniqueURL(in folder: URL, base: String, pathExtension: String) -> URL {
        func candidate(_ number: Int) -> URL {
            let name = number == 1 ? base : "\(base) \(number)"
            let url = folder.appending(path: name)
            return pathExtension.isEmpty ? url : url.appendingPathExtension(pathExtension)
        }
        var number = 1
        while FileManager.default.fileExists(atPath: candidate(number).path) {
            number += 1
        }
        return candidate(number)
    }
}
