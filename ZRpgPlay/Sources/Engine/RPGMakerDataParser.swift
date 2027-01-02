import Foundation

/// Fast, offline Ruby Marshal 4.8 parser for RPG Maker XP/VX/VX Ace `Data/` files.
/// Extracts `Items`, `Weapons`, and `Armors` directly from disk in milliseconds without waiting on the engine's Ruby VM.
enum RPGMakerDataParser {
    private static let dataExtensions = ["rxdata", "rvdata", "rvdata2"]

    static func loadCatalog(from gameRoot: URL) -> [ItemCategory: [CheatCatalogItem]] {
        let dataDir = gameRoot.appendingPathComponent("Data", isDirectory: true)
        let fm = FileManager.default
        guard fm.fileExists(atPath: dataDir.path) else { return [:] }

        let targets: [(category: ItemCategory, baseName: String)] = [
            (.items, "Items"),
            (.weapons, "Weapons"),
            (.armors, "Armors")
        ]

        var result: [ItemCategory: [CheatCatalogItem]] = [:]
        for target in targets {
            for ext in dataExtensions {
                let fileURL = dataDir.appendingPathComponent("\(target.baseName).\(ext)")
                if fm.fileExists(atPath: fileURL.path),
                   let data = try? Data(contentsOf: fileURL) {
                    if let items = parseItemArray(data: data, category: target.category) {
                        result[target.category] = items
                    } else {
                        EngineLogger.shared.log("[Cheats] Marshal parse returned nil for \(fileURL.lastPathComponent) (\(data.count) bytes)")
                    }
                    break
                }
            }
        }
        return result
    }

    static func parseItemArray(data: Data, category: ItemCategory) -> [CheatCatalogItem]? {
        var reader = MarshalReader(data: data)
        guard reader.readHeader(),
              let top = reader.readValue(),
              case .array(let elements) = top else {
            return nil
        }

        var items: [CheatCatalogItem] = []
        items.reserveCapacity(elements.count)
        for (idx, element) in elements.enumerated() {
            guard idx > 0, case .object(let ivars) = element else { continue }
            guard let rawName = ivars["@name"]?.stringValue?
                .replacingOccurrences(of: "\r", with: " ")
                .replacingOccurrences(of: "\n", with: " ")
                .replacingOccurrences(of: "\t", with: " ")
                .trimmingCharacters(in: .whitespacesAndNewlines),
                  !rawName.isEmpty else {
                continue
            }
            let itemId = ivars["@id"]?.intValue ?? idx
            items.append(CheatCatalogItem(id: itemId, name: rawName, category: category))
        }
        return items
    }
}

private enum MarshalValue {
    case `nil`
    case bool(Bool)
    case int(Int)
    case string(String)
    case symbol(String)
    case array([MarshalValue])
    case object([String: MarshalValue])
    case other

    var intValue: Int? {
        if case .int(let v) = self { return v }
        return nil
    }

    var stringValue: String? {
        if case .string(let s) = self { return s }
        return nil
    }
}

private struct MarshalReader {
    private let bytes: [UInt8]
    private var offset: Int = 0
    private var symbols: [String] = []
    private var objects: [MarshalValue] = []
    private var depth: Int = 0

    init(data: Data) {
        self.bytes = [UInt8](data)
    }

    mutating func readHeader() -> Bool {
        guard bytes.count >= 2, bytes[0] == 0x04, bytes[1] == 0x08 else { return false }
        offset = 2
        return true
    }

    private mutating func readByte() -> UInt8? {
        guard offset < bytes.count else { return nil }
        let b = bytes[offset]
        offset += 1
        return b
    }

    private mutating func readBytes(_ count: Int) -> [UInt8]? {
        guard count >= 0, offset + count <= bytes.count else { return nil }
        let slice = Array(bytes[offset..<(offset + count)])
        offset += count
        return slice
    }

    private mutating func readFixnum() -> Int? {
        guard let raw = readByte() else { return nil }
        let c = Int(Int8(bitPattern: raw))
        if c == 0 { return 0 }
        if c >= 6 { return c - 5 }
        if c <= -6 { return c + 5 }
        if c > 0 {
            var val = 0
            for i in 0..<c {
                guard let b = readByte() else { return nil }
                val |= Int(b) << (8 * i)
            }
            return val
        } else {
            let len = -c
            var val = -1
            for i in 0..<len {
                guard let b = readByte() else { return nil }
                val &= ~(0xFF << (8 * i))
                val |= Int(b) << (8 * i)
            }
            return val
        }
    }

    private mutating func readRawString() -> String? {
        guard let len = readFixnum(), let raw = readBytes(len) else { return nil }
        if let utf8 = String(bytes: raw, encoding: .utf8) { return utf8 }
        if let sjis = String(bytes: raw, encoding: .shiftJIS) { return sjis }
        return String(bytes: raw, encoding: .isoLatin1)
    }

    private mutating func readSymbol() -> String? {
        guard let tag = readByte() else { return nil }
        switch tag {
        case 0x3A: // ':'
            guard let name = readRawString() else { return nil }
            symbols.append(name)
            return name
        case 0x3B: // ';'
            guard let idx = readFixnum(), idx >= 0, idx < symbols.count else { return nil }
            return symbols[idx]
        default:
            return nil
        }
    }

    mutating func readValue() -> MarshalValue? {
        guard depth < 64 else { return nil }
        depth += 1
        defer { depth -= 1 }

        guard let tag = readByte() else { return nil }
        switch tag {
        case 0x30: // '0' nil
            return .nil
        case 0x54: // 'T' true
            return .bool(true)
        case 0x46: // 'F' false
            return .bool(false)
        case 0x69: // 'i' Fixnum
            guard let v = readFixnum() else { return nil }
            return .int(v)
        case 0x3A: // ':' Symbol
            guard let name = readRawString() else { return nil }
            symbols.append(name)
            return .symbol(name)
        case 0x3B: // ';' Symbol link
            guard let idx = readFixnum(), idx >= 0, idx < symbols.count else { return nil }
            return .symbol(symbols[idx])
        case 0x40: // '@' Object link
            guard let idx = readFixnum(), idx >= 0, idx < objects.count else { return .other }
            return objects[idx]
        case 0x22: // '"' String
            let slot = reserveObjectSlot()
            guard let str = readRawString() else { return nil }
            let val = MarshalValue.string(str)
            objects[slot] = val
            return val
        case 0x49: // 'I' Instance variables wrapper (common for UTF-8 Strings)
            guard let inner = readValue(), let count = readFixnum() else { return nil }
            for _ in 0..<count {
                guard readSymbol() != nil, readValue() != nil else { return nil }
            }
            return inner
        case 0x5B: // '[' Array
            let slot = reserveObjectSlot()
            guard let count = readFixnum() else { return nil }
            var arr: [MarshalValue] = []
            arr.reserveCapacity(min(count, 4096))
            for _ in 0..<count {
                guard let elem = readValue() else { return nil }
                arr.append(elem)
            }
            let val = MarshalValue.array(arr)
            objects[slot] = val
            return val
        case 0x7B, 0x7D: // '{' Hash or '}' Hash with default
            let slot = reserveObjectSlot()
            guard let count = readFixnum() else { return nil }
            for _ in 0..<count {
                guard readValue() != nil, readValue() != nil else { return nil }
            }
            if tag == 0x7D {
                guard readValue() != nil else { return nil }
            }
            objects[slot] = .other
            return .other
        case 0x6F: // 'o' Object
            let slot = reserveObjectSlot()
            guard readSymbol() != nil, let count = readFixnum() else { return nil }
            var ivars: [String: MarshalValue] = [:]
            for _ in 0..<count {
                guard let key = readSymbol(), let v = readValue() else { return nil }
                ivars[key] = v
            }
            let val = MarshalValue.object(ivars)
            objects[slot] = val
            return val
        case 0x75: // 'u' User-defined (_dump)
            let slot = reserveObjectSlot()
            guard readSymbol() != nil, let len = readFixnum(), readBytes(len) != nil else { return nil }
            objects[slot] = .other
            return .other
        case 0x55: // 'U' UserMarshal (marshal_dump)
            let slot = reserveObjectSlot()
            guard readSymbol() != nil, readValue() != nil else { return nil }
            objects[slot] = .other
            return .other
        case 0x66: // 'f' Float
            let slot = reserveObjectSlot()
            guard let len = readFixnum(), readBytes(len) != nil else { return nil }
            objects[slot] = .other
            return .other
        case 0x6C: // 'l' Bignum
            let slot = reserveObjectSlot()
            guard readByte() != nil, let words = readFixnum(), readBytes(words * 2) != nil else { return nil }
            objects[slot] = .other
            return .other
        case 0x2F: // '/' Regexp
            let slot = reserveObjectSlot()
            guard let len = readFixnum(), readBytes(len) != nil, readByte() != nil else { return nil }
            objects[slot] = .other
            return .other
        case 0x63, 0x6D, 0x4D: // 'c' Class, 'm' Module, 'M' Class/Module
            let slot = reserveObjectSlot()
            guard let len = readFixnum(), readBytes(len) != nil else { return nil }
            objects[slot] = .other
            return .other
        case 0x53: // 'S' Struct
            let slot = reserveObjectSlot()
            guard readSymbol() != nil, let count = readFixnum() else { return nil }
            for _ in 0..<count {
                guard readSymbol() != nil, readValue() != nil else { return nil }
            }
            objects[slot] = .other
            return .other
        case 0x65: // 'e' Extended
            guard readSymbol() != nil, let inner = readValue() else { return nil }
            return inner
        case 0x43: // 'C' UserClass (subclass of String/Array/Hash)
            guard readSymbol() != nil, let inner = readValue() else { return nil }
            return inner
        case 0x64: // 'd' Data
            let slot = reserveObjectSlot()
            guard readSymbol() != nil, readValue() != nil else { return nil }
            objects[slot] = .other
            return .other
        default:
            EngineLogger.shared.log(String(format: "[Cheats] Unhandled Marshal tag 0x%02X at offset %d", tag, offset - 1))
            return nil
        }
    }

    private mutating func reserveObjectSlot() -> Int {
        let idx = objects.count
        objects.append(.nil)
        return idx
    }
}
