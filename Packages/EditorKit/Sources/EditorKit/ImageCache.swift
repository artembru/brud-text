import AppKit

/// Loads images referenced from Markdown for rich mode. Only local files are
/// read (the app makes no network calls), relative paths resolve against the
/// document's folder, and very large files are skipped.
@MainActor
final class ImageCache {
    static let maximumFileSize = 20 * 1024 * 1024
    static let maximumDisplayHeight: CGFloat = 400

    var documentFolder: URL? {
        didSet { if documentFolder != oldValue { images = [:] } }
    }

    /// nil entries remember images that could not be loaded.
    private var images: [String: NSImage?] = [:]

    func image(for source: String) -> NSImage? {
        if let cached = images[source] { return cached }
        let loaded = resolve(source).flatMap(load)
        images[source] = loaded
        return loaded
    }

    /// The size to draw at: the image's own size, scaled down to `width` and
    /// to the maximum height, never up.
    func displaySize(of image: NSImage, fittingWidth width: CGFloat) -> NSSize {
        let size = image.size
        guard size.width > 0, size.height > 0 else { return .zero }
        let scale = min(1, width / size.width, Self.maximumDisplayHeight / size.height)
        return NSSize(width: size.width * scale, height: size.height * scale)
    }

    private func resolve(_ source: String) -> URL? {
        let trimmed = source.trimmingCharacters(in: CharacterSet(charactersIn: "<> "))
        if let url = URL(string: trimmed), let scheme = url.scheme {
            return scheme == "file" ? url : nil // no http, https or other schemes
        }
        let path = trimmed.removingPercentEncoding ?? trimmed
        if path.hasPrefix("/") { return URL(fileURLWithPath: path) }
        return documentFolder?.appending(path: path)
    }

    private func load(_ url: URL) -> NSImage? {
        let size = (try? url.resourceValues(forKeys: [.fileSizeKey]).fileSize) ?? .max
        guard size <= Self.maximumFileSize else { return nil }
        return NSImage(contentsOf: url)
    }
}
