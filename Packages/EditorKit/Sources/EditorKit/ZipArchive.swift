import Foundation

/// A minimal zip writer for the Word export: entries are stored without
/// compression, which every reader accepts and which needs no library.
enum ZipArchive {
    struct Entry {
        let name: String
        let data: Data
    }

    static func stored(_ entries: [Entry]) -> Data {
        var archive = Data()
        var directory = Data()
        for entry in entries {
            let name = Data(entry.name.utf8)
            let crc = crc32(entry.data)
            let offset = UInt32(archive.count)
            archive.append(le32: 0x0403_4B50)
            archive.appendCommonHeader(crc: crc, size: UInt32(entry.data.count), nameLength: UInt16(name.count))
            archive.append(name)
            archive.append(entry.data)

            directory.append(le32: 0x0201_4B50)
            directory.append(le16: 20) // made by: version 2.0
            directory.appendCommonHeader(crc: crc, size: UInt32(entry.data.count), nameLength: UInt16(name.count))
            directory.append(le16: 0) // comment length
            directory.append(le16: 0) // disk number
            directory.append(le16: 0) // internal attributes
            directory.append(le32: 0) // external attributes
            directory.append(le32: offset)
            directory.append(name)
        }
        let directoryOffset = UInt32(archive.count)
        archive.append(directory)
        archive.append(le32: 0x0605_4B50)
        archive.append(le16: 0)
        archive.append(le16: 0)
        archive.append(le16: UInt16(entries.count))
        archive.append(le16: UInt16(entries.count))
        archive.append(le32: UInt32(directory.count))
        archive.append(le32: directoryOffset)
        archive.append(le16: 0)
        return archive
    }

    private static let crcTable: [UInt32] = (0 ..< 256).map { index in
        var value = UInt32(index)
        for _ in 0 ..< 8 {
            value = value & 1 == 1 ? 0xEDB8_8320 ^ (value >> 1) : value >> 1
        }
        return value
    }

    static func crc32(_ data: Data) -> UInt32 {
        var crc: UInt32 = 0xFFFF_FFFF
        for byte in data {
            crc = crcTable[Int((crc ^ UInt32(byte)) & 0xFF)] ^ (crc >> 8)
        }
        return crc ^ 0xFFFF_FFFF
    }
}

private extension Data {
    mutating func append(le16 value: UInt16) {
        Swift.withUnsafeBytes(of: value.littleEndian) { append(contentsOf: $0) }
    }

    mutating func append(le32 value: UInt32) {
        Swift.withUnsafeBytes(of: value.littleEndian) { append(contentsOf: $0) }
    }

    /// The fields the local header and the directory entry share.
    mutating func appendCommonHeader(crc: UInt32, size: UInt32, nameLength: UInt16) {
        append(le16: 20) // version needed: 2.0
        append(le16: 0x0800) // flags: names are UTF-8
        append(le16: 0) // method: stored
        append(le16: 0) // time
        append(le16: 0x21) // date: 1 January 1980
        append(le32: crc)
        append(le32: size) // compressed size
        append(le32: size)
        append(le16: nameLength)
        append(le16: 0) // extra field length
    }
}
