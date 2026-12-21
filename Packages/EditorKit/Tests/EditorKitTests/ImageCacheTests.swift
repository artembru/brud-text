import AppKit
@testable import EditorKit
import Testing

@MainActor
struct ImageCacheTests {
    private let brandFolder = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
        .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
        .appending(path: "docs/brand")

    @Test func relativePathsResolveAgainstTheDocumentFolder() {
        let cache = ImageCache()
        cache.documentFolder = brandFolder
        #expect(cache.image(for: "logo-b-white.png") != nil)
        #expect(cache.image(for: "missing.png") == nil)
    }

    @Test func remoteImagesAreNeverFetched() {
        let cache = ImageCache()
        #expect(cache.image(for: "https://example.com/a.png") == nil)
        #expect(cache.image(for: "http://example.com/a.png") == nil)
    }

    @Test func imagesScaleDownToFitButNeverUp() {
        let cache = ImageCache()
        let wide = NSImage(size: NSSize(width: 1000, height: 500))
        let small = NSImage(size: NSSize(width: 100, height: 50))
        let tall = NSImage(size: NSSize(width: 100, height: 2000))
        #expect(cache.displaySize(of: wide, fittingWidth: 500) == NSSize(width: 500, height: 250))
        #expect(cache.displaySize(of: small, fittingWidth: 500) == NSSize(width: 100, height: 50))
        #expect(cache.displaySize(of: tall, fittingWidth: 500).height == ImageCache.maximumDisplayHeight)
    }
}
