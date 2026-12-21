import CoreServices
import Foundation

/// Reports folders that changed anywhere below a root, using one FSEvents
/// stream instead of a watcher per folder. Events are coalesced by the
/// stream's latency so a burst of saves causes one refresh.
@MainActor
public final class FolderWatcher {
    private final class Callback {
        let onChange: @MainActor ([URL]) -> Void
        init(onChange: @escaping @MainActor ([URL]) -> Void) { self.onChange = onChange }
    }

    private var stream: FSEventStreamRef?
    private let callback: Callback

    public init?(folder: URL, onChange: @escaping @MainActor ([URL]) -> Void) {
        callback = Callback(onChange: onChange)
        var context = FSEventStreamContext(
            version: 0,
            info: Unmanaged.passUnretained(callback).toOpaque(),
            retain: nil,
            release: nil,
            copyDescription: nil
        )
        let handler: FSEventStreamCallback = { _, info, count, paths, _, _ in
            guard let info else { return }
            let callback = Unmanaged<Callback>.fromOpaque(info).takeUnretainedValue()
            // With kFSEventStreamCreateFlagUseCFTypes the paths arrive as a CFArray.
            let pathArray = unsafeBitCast(paths, to: NSArray.self)
            let folders = (0 ..< count).compactMap { pathArray[$0] as? String }
                .map { URL(fileURLWithPath: $0, isDirectory: true) }
            // The stream is scheduled on the main queue.
            MainActor.assumeIsolated { callback.onChange(folders) }
        }
        guard let stream = FSEventStreamCreate(
            nil,
            handler,
            &context,
            [folder.path] as CFArray,
            FSEventStreamEventId(kFSEventStreamEventIdSinceNow),
            FolderWatcherTiming.latency,
            FSEventStreamCreateFlags(kFSEventStreamCreateFlagUseCFTypes)
        ) else { return nil }
        self.stream = stream
        FSEventStreamSetDispatchQueue(stream, .main)
        FSEventStreamStart(stream)
    }

    public func stop() {
        guard let stream else { return }
        FSEventStreamStop(stream)
        FSEventStreamInvalidate(stream)
        FSEventStreamRelease(stream)
        self.stream = nil
    }
}

private enum FolderWatcherTiming {
    static let latency: CFTimeInterval = 0.3
}
