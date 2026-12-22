// Writes the .DS_Store that tells Finder how to show the installer volume:
// window size, background picture and icon positions. Finder isn't involved,
// so this needs no permission to control it and works in CI.
// Usage: swift scripts/installer/write-layout.swift <mounted volume>
//
// The file is a "buddy allocator" holding a B-tree. This tree is one leaf,
// so the blocks are at fixed places (all numbers are big-endian):
//   0x20 tree header, 0x800 block list, 0x1000 leaf with the records
import Foundation

let window = (width: 640, height: 400), titleBarHeight = 28
let iconSize = 128, labelSize = 13
let iconPositions = ["Brud Text.app": (x: 170, y: 160), "Applications": (x: 470, y: 160)]
let backgroundPath = ".background/background.tiff"
let leafSize = 0x1000

func fail(_ message: String) -> Never {
    FileHandle.standardError.write(Data((message + "\n").utf8))
    exit(1)
}

func bigEndian(_ value: Int) -> Data {
    withUnsafeBytes(of: UInt32(value).bigEndian) { Data($0) }
}

/// Finder finds the picture through an alias record. Only the old C calls
/// make those, and Swift hides them, so they are looked up by name.
func aliasRecord(of path: String) -> Data {
    typealias MakeRef = @convention(c) (UnsafePointer<CChar>, UnsafeMutableRawPointer, UnsafeMutableRawPointer?)
        -> Int32
    typealias MakeAlias = @convention(c) (
        UnsafeRawPointer?, UnsafeRawPointer, UnsafeMutablePointer<UnsafeMutablePointer<UnsafeMutableRawPointer>?>
    ) -> Int16
    typealias AliasSize = @convention(c) (UnsafeMutablePointer<UnsafeMutableRawPointer>) -> Int
    let coreServices = dlopen("/System/Library/Frameworks/CoreServices.framework/CoreServices", RTLD_NOW)
    guard let makeRef = dlsym(coreServices, "FSPathMakeRef"), let makeAlias = dlsym(coreServices, "FSNewAlias"),
          let aliasSize = dlsym(coreServices, "GetAliasSize")
    else { fail("This macOS cannot make alias records") }
    var reference = [UInt8](repeating: 0, count: 80) // sizeof(FSRef)
    var alias: UnsafeMutablePointer<UnsafeMutableRawPointer>?
    guard unsafeBitCast(makeRef, to: MakeRef.self)(path, &reference, nil) == 0,
          unsafeBitCast(makeAlias, to: MakeAlias.self)(nil, reference, &alias) == 0, let alias
    else { fail("Cannot make an alias of \(path)") }
    return Data(bytes: alias.pointee, count: unsafeBitCast(aliasSize, to: AliasSize.self)(alias))
}

struct Record {
    let file: String, property: String, type: String, value: Data

    static func blob(_ file: String, _ property: String, _ value: Data) -> Record {
        Record(file: file, property: property, type: "blob", value: bigEndian(value.count) + value)
    }

    static func plist(_ file: String, _ property: String, _ value: [String: Any]) -> Record {
        guard let data = try? PropertyListSerialization.data(fromPropertyList: value, format: .binary, options: 0)
        else { fail("Cannot encode \(property)") }
        return blob(file, property, data)
    }

    var encoded: Data {
        let name = Array(file.utf16)
        return bigEndian(name.count) + name.reduce(into: Data()) { $0 += [UInt8($1 >> 8), UInt8($1 & 0xFF)] }
            + Data(property.utf8) + Data(type.utf8) + value
    }
}

guard CommandLine.arguments.count == 2 else { fail("Usage: write-layout.swift <mounted volume>") }
let volume = URL(fileURLWithPath: CommandLine.arguments[1])

var records: [Record] = [
    .plist(".", "bwsp", [
        "WindowBounds": "{{200, 200}, {\(window.width), \(window.height + titleBarHeight)}}",
        "ShowSidebar": false, "ContainerShowSidebar": false, "ShowToolbar": false,
        "ShowStatusBar": false, "ShowPathbar": false, "ShowTabView": false,
    ]),
    .plist(".", "icvp", [
        "viewOptionsVersion": 1, "arrangeBy": "none",
        "backgroundType": 2, "backgroundImageAlias": aliasRecord(of: volume.appending(path: backgroundPath).path),
        "backgroundColorRed": 1.0, "backgroundColorGreen": 1.0, "backgroundColorBlue": 1.0,
        "iconSize": Double(iconSize), "textSize": Double(labelSize), "labelOnBottom": true,
        "showIconPreview": false, "showItemInfo": false,
        "gridSpacing": 100.0, "gridOffsetX": 0.0, "gridOffsetY": 0.0,
    ]),
    Record(file: ".", property: "vSrn", type: "long", value: bigEndian(1)),
]
for (name, position) in iconPositions {
    let place = bigEndian(position.x) + bigEndian(position.y) + bigEndian(0xFFFF_FFFF) + bigEndian(0xFFFF_0000)
    records.append(.blob(name, "Iloc", place))
}

records.sort { ($0.file.lowercased(), $0.property) < ($1.file.lowercased(), $1.property) }

var leaf = bigEndian(0) + bigEndian(records.count) + records.reduce(into: Data()) { $0 += $1.encoded }
guard leaf.count <= leafSize else { fail("The layout doesn't fit in one block") }

/// A block's address holds its offset, and its size as a power of two in the low bits.
let blockAddresses = [0x800 | 11, 0x20 | 5, 0x1000 | 12]
var blockList = bigEndian(blockAddresses.count) + bigEndian(0)
for index in 0 ..< 256 {
    blockList += bigEndian(index < blockAddresses.count ? blockAddresses[index] : 0)
}

blockList += bigEndian(1) + Data([4]) + Data("DSDB".utf8) + bigEndian(1) // the tree header is block 1
/// What is unused, by size: every block between and after the three above.
let freeSizes = Set(6 ... 10).union(13 ... 30)
for power in 0 ..< 32 {
    blockList += freeSizes.contains(power) ? bigEndian(1) + bigEndian(1 << power) : bigEndian(0)
}

/// The leaf is block 2, there are no levels above it, and it is the only node.
let treeHeader = bigEndian(2) + bigEndian(0) + bigEndian(records.count) + bigEndian(1) + bigEndian(leafSize)

var file = Data(count: 0x1000 + leafSize)
file.replaceSubrange(0 ..< 16, with: Data("Bud1".utf8) + bigEndian(0x800) + bigEndian(0x800) + bigEndian(0x800))
file.replaceSubrange(0x20 ..< 0x20 + treeHeader.count, with: treeHeader)
file.replaceSubrange(0x800 ..< 0x800 + blockList.count, with: blockList)
file.replaceSubrange(0x1000 ..< 0x1000 + leaf.count, with: leaf)
do {
    try (bigEndian(1) + file).write(to: volume.appending(path: ".DS_Store"))
} catch { fail("Cannot write the layout: \(error)") }
