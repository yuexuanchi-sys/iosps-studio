import Foundation

/// The descriptor subset used by adjustments, horizontal text and geometry records.
nonisolated indirect enum PSDDescriptorField {
    case integer(Int)
    case double(Double)
    case boolean(Bool)
    case unicode(String)
    case enumeration(String, String)
    case object(String, [(String, PSDDescriptorField)])
    case data(Data)

    func encode(in bytes: inout PSDBytes) {
        switch self {
        case .integer(let value):
            bytes.ascii("long")
            bytes.i32(value)
        case .double(let value):
            bytes.ascii("doub")
            bytes.f64(value)
        case .boolean(let value):
            bytes.ascii("bool")
            bytes.u8(value ? 1 : 0)
        case .unicode(let value):
            bytes.ascii("TEXT")
            bytes.unicode(value)
        case .enumeration(let type, let name):
            bytes.ascii("enum")
            bytes.identifier(type)
            bytes.identifier(name)
        case .object(let classID, let fields):
            bytes.ascii("Objc")
            bytes.descriptor(classID: classID, fields: fields)
        case .data(let value):
            bytes.ascii("tdta")
            bytes.data(value, lengthPrefixed: true)
        }
    }
}

extension PSDBytes {
    nonisolated mutating func f64(_ value: Double) {
        let bits = value.bitPattern
        u32(Int(bits >> 32))
        u32(Int(bits & UInt64(UInt32.max)))
    }

    nonisolated mutating func unicode(_ value: String) {
        u32(value.utf16.count)
        for unit in value.utf16 { u16(Int(unit)) }
    }

    nonisolated mutating func identifier(_ id: String) {
        let count = id.utf8.count
        u32(count == 4 ? 0 : count)
        ascii(id)
    }

    nonisolated mutating func descriptor(classID: String, fields: [(String, PSDDescriptorField)], versioned: Bool = false) {
        if versioned { u32(16) }
        unicode("")
        identifier(classID)
        u32(fields.count)
        for (name, value) in fields {
            identifier(name)
            value.encode(in: &self)
        }
    }
}
