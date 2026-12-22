import Foundation

/// The system calls behind `DefaultAppChanges`, so no test changes a real default.
@MainActor
public protocol DefaultAppSystem {
    func type(ofExtension fileExtension: String) -> FileType?
    /// The bundle identifier of the app that opens files of this type.
    func defaultApp(for typeIdentifier: String) -> String?
    /// Asks macOS to make this app the default. macOS has the person confirm
    /// and may report a refusal as an error, or not at all.
    func requestDefault(for typeIdentifier: String) async throws
}

/// Makes this app the default for the formats a person picked, one after
/// another, and reads back what macOS really did.
@MainActor
public final class DefaultAppChanges {
    public struct Change: Equatable, Sendable {
        public let format: TextFormat
        let typeIdentifier: String
    }

    public struct Outcome: Equatable, Sendable {
        public var changed: [String] = []
        /// Declined in macOS's question, or failed.
        public var unchanged: [String] = []
        public var notAsked: [String] = []
        /// Left-out file types whose default app macOS changed along the way.
        public var alsoAffected: [String] = []
    }

    private let system: any DefaultAppSystem
    private let bundleID: String
    private let readBackDelay: Duration
    public private(set) var isCancelled = false

    public init(system: any DefaultAppSystem, bundleID: String, readBackDelay: Duration = .milliseconds(200)) {
        self.system = system
        self.bundleID = bundleID
        self.readBackDelay = readBackDelay
    }

    /// The group's formats this app doesn't open yet: one confirmation each.
    public func pending(in group: FormatGroup) -> [Change] {
        var seen: Set<String> = []
        return group.formats.compactMap { format in
            guard let type = system.type(ofExtension: format.fileExtension), type.isAllowed,
                  !isDefault(for: type.identifier), seen.insert(type.identifier).inserted
            else { return nil }
            return Change(format: format, typeIdentifier: type.identifier)
        }
    }

    /// Stops after the question that is open; macOS can't take that one back.
    public func cancel() {
        isCancelled = true
    }

    public func run(_ changes: [Change], progress: (Int, Change) -> Void) async -> Outcome {
        isCancelled = false
        var outcome = Outcome()
        let others = FileType.leftOut.sorted()
        let othersBefore = others.map(system.defaultApp)
        for (index, change) in changes.enumerated() {
            if isCancelled {
                outcome.notAsked.append(change.format.name)
                continue
            }
            progress(index, change)
            if await makeDefault(change) {
                outcome.changed.append(change.format.name)
            } else {
                outcome.unchanged.append(change.format.name)
            }
        }
        outcome.alsoAffected = zip(others, othersBefore).filter { system.defaultApp(for: $0) != $1 }.map(\.0)
        return outcome
    }

    private func makeDefault(_ change: Change) async -> Bool {
        // An earlier change can cover this type too.
        if isDefault(for: change.typeIdentifier) { return true }
        do {
            try await system.requestDefault(for: change.typeIdentifier)
        } catch {
            NSLog("Brud Text: the default app for %@ was not changed: %@", change.typeIdentifier, "\(error)")
            return isDefault(for: change.typeIdentifier)
        }
        // macOS can take a moment to report the new default.
        for _ in 0 ..< 5 where !isDefault(for: change.typeIdentifier) {
            try? await Task.sleep(for: readBackDelay)
        }
        return isDefault(for: change.typeIdentifier)
    }

    private func isDefault(for typeIdentifier: String) -> Bool {
        // Letter case differs between macOS's own records and the app's.
        system.defaultApp(for: typeIdentifier)?.lowercased() == bundleID.lowercased()
    }
}
