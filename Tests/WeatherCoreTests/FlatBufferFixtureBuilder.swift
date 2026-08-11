import Foundation

indirect enum FlatBufferFixtureValue {
    case uint8(UInt8)
    case int8(Int8)
    case uint16(UInt16)
    case uint32(UInt32)
    case float(Float)
    case string(String)
    case table([Int: FlatBufferFixtureValue])
    case tables([[Int: FlatBufferFixtureValue]])
    case strings([String])
    case bytes([UInt8])
}

struct FlatBufferFixtureBuilder {
    private var data = Data(repeating: 0, count: 4)

    static func build(root: [Int: FlatBufferFixtureValue]) -> Data {
        var builder = Self()
        let rootPosition = builder.appendTable(root)
        builder.patch(UInt32(rootPosition), at: 0)
        return builder.data
    }

    private mutating func appendTable(_ fields: [Int: FlatBufferFixtureValue]) -> Int {
        let slotCount = (fields.keys.max() ?? -1) + 1
        let vtableStart = data.count
        append(UInt16(4 + slotCount * 2))
        append(UInt16(4 + slotCount * 4))
        for index in 0..<slotCount {
            append(UInt16(fields[index] == nil ? 0 : 4 + index * 4))
        }
        align(to: 4)

        let tableStart = data.count
        append(Int32(tableStart - vtableStart))
        data.append(Data(repeating: 0, count: slotCount * 4))

        var references: [(position: Int, value: FlatBufferFixtureValue)] = []
        for (index, value) in fields.sorted(by: { $0.key < $1.key }) {
            let position = tableStart + 4 + index * 4
            switch value {
            case .uint8(let value): patch(value, at: position)
            case .int8(let value): patch(value, at: position)
            case .uint16(let value): patch(value, at: position)
            case .uint32(let value): patch(value, at: position)
            case .float(let value): patch(value.bitPattern, at: position)
            case .string, .table, .tables, .strings, .bytes:
                references.append((position, value))
            }
        }

        for reference in references {
            let target = appendReference(reference.value)
            patch(UInt32(target - reference.position), at: reference.position)
        }
        return tableStart
    }

    private mutating func appendReference(_ value: FlatBufferFixtureValue) -> Int {
        switch value {
        case .string(let value): appendString(value)
        case .table(let fields): appendTable(fields)
        case .tables(let tables): appendTables(tables)
        case .strings(let strings): appendStrings(strings)
        case .bytes(let bytes): appendBytes(bytes)
        case .uint8, .int8, .uint16, .uint32, .float:
            preconditionFailure("Scalar fields are stored inline")
        }
    }

    private mutating func appendString(_ string: String) -> Int {
        align(to: 4)
        let start = data.count
        let bytes = Array(string.utf8)
        append(UInt32(bytes.count))
        data.append(contentsOf: bytes)
        data.append(0)
        return start
    }

    private mutating func appendTables(_ tables: [[Int: FlatBufferFixtureValue]]) -> Int {
        align(to: 4)
        let start = data.count
        append(UInt32(tables.count))
        let entries = data.count
        data.append(Data(repeating: 0, count: tables.count * 4))
        for (index, table) in tables.enumerated() {
            let entry = entries + index * 4
            let target = appendTable(table)
            patch(UInt32(target - entry), at: entry)
        }
        return start
    }

    private mutating func appendStrings(_ strings: [String]) -> Int {
        align(to: 4)
        let start = data.count
        append(UInt32(strings.count))
        let entries = data.count
        data.append(Data(repeating: 0, count: strings.count * 4))
        for (index, string) in strings.enumerated() {
            let entry = entries + index * 4
            let target = appendString(string)
            patch(UInt32(target - entry), at: entry)
        }
        return start
    }

    private mutating func appendBytes(_ bytes: [UInt8]) -> Int {
        align(to: 4)
        let start = data.count
        append(UInt32(bytes.count))
        data.append(contentsOf: bytes)
        return start
    }

    private mutating func align(to alignment: Int) {
        let padding = (alignment - data.count % alignment) % alignment
        data.append(Data(repeating: 0, count: padding))
    }

    private mutating func append<T: FixedWidthInteger>(_ value: T) {
        withUnsafeBytes(of: value.littleEndian) { data.append(contentsOf: $0) }
    }

    private mutating func patch<T: FixedWidthInteger>(_ value: T, at position: Int) {
        withUnsafeBytes(of: value.littleEndian) {
            data.replaceSubrange(position..<(position + $0.count), with: $0)
        }
    }
}
