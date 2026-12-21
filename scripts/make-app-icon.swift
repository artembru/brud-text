// Draws the app icon from docs/brand/logo-b-transparent.png: the B mark with
// the word "text" under it, on white, following docs/brand/README.md.
// Usage: swift scripts/make-app-icon.swift  (run from the repository root)
import AppKit

let logoPath = "docs/brand/logo-b-transparent.png"
let iconSet = "App/Resources/Assets.xcassets/AppIcon.appiconset"
let ink = NSColor(srgbRed: 0x1F / 255, green: 0x1F / 255, blue: 0x1F / 255, alpha: 1)
let rule = NSColor(srgbRed: 0xE8 / 255, green: 0xE8 / 255, blue: 0xE8 / 255, alpha: 1)
let wordFontName = "Quicksand-Medium" // falls back to the system rounded font

func fail(_ message: String) -> Never {
    FileHandle.standardError.write(Data((message + "\n").utf8))
    exit(1)
}

guard let logo = NSImage(contentsOfFile: logoPath),
      let logoCG = logo.cgImage(forProposedRect: nil, context: nil, hints: nil)
else { fail("Cannot read \(logoPath)") }

/// Bounding box of the non-transparent pixels, so the mark is placed by its ink.
func opaqueBounds(of image: CGImage) -> CGRect {
    let width = image.width, height = image.height
    var pixels = [UInt8](repeating: 0, count: width * height * 4)
    guard let context = CGContext(
        data: &pixels, width: width, height: height, bitsPerComponent: 8, bytesPerRow: width * 4,
        space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
    ) else { fail("Cannot scan the logo") }
    context.draw(image, in: CGRect(x: 0, y: 0, width: width, height: height))
    var minX = width, minY = height, maxX = 0, maxY = 0
    for y in 0 ..< height {
        for x in 0 ..< width where pixels[(y * width + x) * 4 + 3] > 8 {
            minX = min(minX, x); maxX = max(maxX, x); minY = min(minY, y); maxY = max(maxY, y)
        }
    }
    // Bitmap rows run top-down; CGImage cropping expects the same.
    return CGRect(x: minX, y: height - 1 - maxY, width: maxX - minX + 1, height: maxY - minY + 1)
}

guard let mark = logoCG.cropping(to: opaqueBounds(of: logoCG)) else { fail("Cannot crop the logo") }

func wordFont(size: CGFloat) -> NSFont {
    if let font = NSFont(name: wordFontName, size: size) { return font }
    let base = NSFont.systemFont(ofSize: size, weight: .medium)
    let rounded = base.fontDescriptor.withDesign(.rounded) ?? base.fontDescriptor
    return NSFont(descriptor: rounded, size: size) ?? base
}

/// Renders the icon on the 1024-point macOS grid at the given pixel size.
func renderIcon(pixels: Int) -> Data {
    guard let bitmap = NSBitmapImageRep(
        bitmapDataPlanes: nil, pixelsWide: pixels, pixelsHigh: pixels, bitsPerSample: 8,
        samplesPerPixel: 4, hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB,
        bytesPerRow: 0, bitsPerPixel: 0
    ) else { fail("Cannot make a bitmap") }
    NSGraphicsContext.saveGraphicsState()
    NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: bitmap)
    let scale = CGFloat(pixels) / 1024
    NSGraphicsContext.current?.cgContext.scaleBy(x: scale, y: scale)

    let body = NSRect(x: 100, y: 100, width: 824, height: 824)
    let shape = NSBezierPath(roundedRect: body, xRadius: 185, yRadius: 185)
    NSColor.white.setFill()
    shape.fill()
    rule.setStroke()
    shape.lineWidth = 4
    shape.stroke()

    let markWidth: CGFloat = 470
    let markHeight = markWidth * CGFloat(mark.height) / CGFloat(mark.width)
    let markRect = NSRect(x: 512 - markWidth / 2, y: 430, width: markWidth, height: markHeight)
    NSGraphicsContext.current?.cgContext.draw(mark, in: markRect)

    let word = NSAttributedString(string: "text", attributes: [
        .font: wordFont(size: 150), .foregroundColor: ink,
    ])
    let wordSize = word.size()
    word.draw(at: NSPoint(x: 512 - wordSize.width / 2, y: 225))

    NSGraphicsContext.restoreGraphicsState()
    guard let png = bitmap.representation(using: .png, properties: [:]) else { fail("Cannot encode PNG") }
    return png
}

let sizes: [(points: Int, scale: Int)] = [(16, 1), (16, 2), (32, 1), (32, 2), (128, 1), (128, 2),
                                          (256, 1), (256, 2), (512, 1), (512, 2)]
try? FileManager.default.createDirectory(atPath: iconSet, withIntermediateDirectories: true)
var images: [[String: String]] = []
for size in sizes {
    let name = "icon_\(size.points)x\(size.points)\(size.scale == 2 ? "@2x" : "").png"
    do {
        try renderIcon(pixels: size.points * size.scale).write(to: URL(fileURLWithPath: "\(iconSet)/\(name)"))
    } catch { fail("Cannot write \(name): \(error)") }
    images.append(["idiom": "mac", "size": "\(size.points)x\(size.points)", "scale": "\(size.scale)x",
                   "filename": name])
}

let contents: [String: Any] = ["images": images, "info": ["author": "xcode", "version": 1]]
guard let json = try? JSONSerialization.data(withJSONObject: contents, options: [.prettyPrinted, .sortedKeys])
else { fail("Cannot encode Contents.json") }
FileManager.default.createFile(atPath: "\(iconSet)/Contents.json", contents: json)
FileManager.default.createFile(
    atPath: "App/Resources/Assets.xcassets/Contents.json",
    contents: Data(#"{"info":{"author":"xcode","version":1}}"#.utf8)
)
print("Wrote \(iconSet)")
