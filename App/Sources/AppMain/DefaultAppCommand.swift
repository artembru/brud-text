import AppKit
import UniformTypeIdentifiers
import WorkspaceKit

/// Brud Text ▸ Make Default for Text and Code Files…. macOS shows its own
/// confirmation for each type, so the person decides; the app never changes a
/// default by itself.
@MainActor
enum DefaultAppCommand {
    private static var window: DefaultAppWindowController?

    static func showWindow() {
        // A run goes on after its window is closed; show that one again.
        if window?.isRunning != true, window?.window?.isVisible != true {
            window = DefaultAppWindowController(changes: makeChanges())
        }
        window?.showWindow(nil)
    }

    private static func makeChanges() -> DefaultAppChanges {
        DefaultAppChanges(
            system: WorkspaceDefaultApps(),
            bundleID: Bundle.main.bundleIdentifier ?? AppIdentity.releasedBundleID
        )
    }
}

private struct WorkspaceDefaultApps: DefaultAppSystem {
    func type(ofExtension fileExtension: String) -> FileType? {
        UTType(filenameExtension: fileExtension).map { type in
            FileType(
                identifier: type.identifier,
                supertypes: Set(type.supertypes.map(\.identifier)),
                isDynamic: type.isDynamic
            )
        }
    }

    func defaultApp(for typeIdentifier: String) -> String? {
        UTType(typeIdentifier)
            .flatMap { NSWorkspace.shared.urlForApplication(toOpen: $0) }
            .flatMap { Bundle(url: $0)?.bundleIdentifier }
    }

    func requestDefault(for typeIdentifier: String) async throws {
        guard let type = UTType(typeIdentifier) else { throw CocoaError(.featureUnsupported) }
        try await NSWorkspace.shared.setDefaultApplication(at: Bundle.main.bundleURL, toOpen: type)
    }
}
