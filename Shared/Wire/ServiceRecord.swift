import dnssd
import Foundation

/// How the iMac announces itself with Bonjour.
enum ServiceRecord {
    static let type = "_sidepane._tcp"
    private static let idKey = "id"

    static func text(for id: UUID) -> [UInt8] {
        let entry = Array("\(idKey)=\(id.uuidString)".utf8)
        return [UInt8(entry.count)] + entry
    }

    static func id(length: UInt16, text: UnsafePointer<UInt8>?) -> UUID? {
        var valueLength: UInt8 = 0
        guard let value = TXTRecordGetValuePtr(length, text, idKey, &valueLength) else { return nil }
        let bytes = UnsafeRawBufferPointer(start: value, count: Int(valueLength))
        return UUID(uuidString: String(decoding: bytes, as: UTF8.self))
    }
}
