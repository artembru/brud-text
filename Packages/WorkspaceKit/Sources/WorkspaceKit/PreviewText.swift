import Foundation

/// The start of a file, for the Finder preview. Only that much is read, so a
/// huge file previews as fast as a small one.
public struct PreviewText: Equatable, Sendable {
    public let text: String
    /// True when the file goes on after `text`.
    public let isTruncated: Bool

    /// Reads at most `characterLimit` UTF-16 units of the file's text.
    public init(contentsOf url: URL, characterLimit: Int) throws {
        let handle = try FileHandle(forReadingFrom: url)
        defer { try? handle.close() }
        // No encoding the codec knows takes more than 4 bytes for a unit.
        let byteLimit = characterLimit * 4
        var data = try handle.read(upToCount: byteLimit + 1) ?? Data()
        let isCut = data.count > byteLimit
        if isCut { data = Self.droppingPartialCharacter(data.prefix(byteLimit)) }
        let decoded = try TextFileCodec.decode(data).text as NSString
        guard decoded.length > characterLimit else {
            text = decoded as String
            isTruncated = isCut
            return
        }
        // A character split in two would show as a replacement mark.
        let start = decoded.rangeOfComposedCharacterSequence(at: characterLimit).location
        text = decoded.substring(to: start)
        isTruncated = true
    }

    /// A UTF-8 character cut in half would make the whole text look like
    /// another encoding.
    private static func droppingPartialCharacter(_ data: Data) -> Data {
        let bytes = [UInt8](data.suffix(4))
        guard let lead = bytes.lastIndex(where: { $0 & 0xC0 != 0x80 }) else { return data }
        let length = switch bytes[lead] {
        case 0xC2 ... 0xDF: 2
        case 0xE0 ... 0xEF: 3
        case 0xF0 ... 0xF4: 4
        default: 1
        }
        let present = bytes.count - lead
        return present < length ? data.dropLast(present) : data
    }
}
