import Foundation

struct FlatBufferReader: Sendable {
    enum ReadError: Error, LocalizedError {
        case invalidData

        var errorDescription: String? {
            "Weather.app returned an unsupported cached weather payload."
        }
    }

    let data: Data

    func root() throws -> Table {
        guard data.count >= 8 else { throw ReadError.invalidData }
        let position = Int(read(UInt32.self, at: 0))
        guard position > 0, position < data.count else { throw ReadError.invalidData }
        return Table(reader: self, position: position)
    }

    func read<T: FixedWidthInteger>(_ type: T.Type, at position: Int) -> T {
        guard position >= 0, position + MemoryLayout<T>.size <= data.count else { return 0 }
        return data.withUnsafeBytes { bytes in
            T(littleEndian: bytes.loadUnaligned(fromByteOffset: position, as: T.self))
        }
    }

    func readFloat(at position: Int) -> Float {
        Float(bitPattern: read(UInt32.self, at: position))
    }

    struct Table: Sendable {
        let reader: FlatBufferReader
        let position: Int

        func field(_ index: Int) -> Int? {
            let distance = Int(reader.read(Int32.self, at: position))
            let vtable = position - distance
            guard vtable >= 0 else { return nil }
            let length = Int(reader.read(UInt16.self, at: vtable))
            let entry = vtable + 4 + (index * 2)
            guard entry + 2 <= vtable + length else { return nil }
            let offset = Int(reader.read(UInt16.self, at: entry))
            return offset == 0 ? nil : position + offset
        }

        func table(_ index: Int) -> Table? {
            guard let field = field(index) else { return nil }
            let relative = Int(reader.read(UInt32.self, at: field))
            guard relative > 0 else { return nil }
            return Table(reader: reader, position: field + relative)
        }

        func string(_ index: Int) -> String? {
            guard let field = field(index) else { return nil }
            let start = field + Int(reader.read(UInt32.self, at: field))
            let count = Int(reader.read(UInt32.self, at: start))
            let bytesStart = start + 4
            guard count >= 0, bytesStart + count <= reader.data.count else { return nil }
            return String(data: reader.data[bytesStart..<(bytesStart + count)], encoding: .utf8)
        }

        func tables(_ index: Int) -> [Table] {
            guard let vector = vector(index) else { return [] }
            return (0..<vector.count).compactMap { item in
                let entry = vector.start + (item * 4)
                let relative = Int(reader.read(UInt32.self, at: entry))
                guard relative > 0 else { return nil }
                return Table(reader: reader, position: entry + relative)
            }
        }

        func strings(_ index: Int) -> [String] {
            guard let vector = vector(index) else { return [] }
            return (0..<vector.count).compactMap { item in
                let entry = vector.start + (item * 4)
                let target = entry + Int(reader.read(UInt32.self, at: entry))
                let count = Int(reader.read(UInt32.self, at: target))
                let start = target + 4
                guard count >= 0, start + count <= reader.data.count else { return nil }
                return String(data: reader.data[start..<(start + count)], encoding: .utf8)
            }
        }

        func uint8s(_ index: Int) -> [UInt8] {
            guard let vector = vector(index) else { return [] }
            return (0..<vector.count).map { reader.read(UInt8.self, at: vector.start + $0) }
        }

        func vector(_ index: Int) -> (start: Int, count: Int)? {
            guard let field = field(index) else { return nil }
            let target = field + Int(reader.read(UInt32.self, at: field))
            let count = Int(reader.read(UInt32.self, at: target))
            guard count >= 0, target + 4 <= reader.data.count else { return nil }
            return (target + 4, count)
        }

        func uint8(_ index: Int, default value: UInt8 = 0) -> UInt8 {
            field(index).map { reader.read(UInt8.self, at: $0) } ?? value
        }

        func int8(_ index: Int, default value: Int8 = 0) -> Int8 {
            field(index).map { reader.read(Int8.self, at: $0) } ?? value
        }

        func uint16(_ index: Int, default value: UInt16 = 0) -> UInt16 {
            field(index).map { reader.read(UInt16.self, at: $0) } ?? value
        }

        func uint32(_ index: Int, default value: UInt32 = 0) -> UInt32 {
            field(index).map { reader.read(UInt32.self, at: $0) } ?? value
        }

        func optionalUInt32(_ index: Int) -> UInt32? {
            field(index).map { reader.read(UInt32.self, at: $0) }
        }

        func float(_ index: Int, default value: Float = 0) -> Float {
            field(index).map { reader.readFloat(at: $0) } ?? value
        }

        func bool(_ index: Int, default value: Bool = false) -> Bool {
            uint8(index, default: value ? 1 : 0) != 0
        }
    }
}
