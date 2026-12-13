import Foundation

/// 极简 protobuf wire-format 解码器（只实现 varint / length-delimited / fixed32/64）。
/// 用途：解析 discovery lookup 返回的 AccessPoint protobuf，零第三方依赖。
struct PBField {
    let number: Int
    let wireType: Int
    var varint: UInt64? = nil
    var data: Data? = nil
}

enum PBError: Error { case malformed, overflow }

struct Protobuf {
    static func decode(_ buf: Data) throws -> [PBField] {
        var out: [PBField] = []
        var i = buf.startIndex
        let end = buf.endIndex

        func readVarint(_ i: inout Data.Index) throws -> UInt64 {
            var value: UInt64 = 0
            var shift: UInt64 = 0
            while i < end {
                let b = buf[i]; i = buf.index(after: i)
                value |= UInt64(b & 0x7F) << shift
                if b & 0x80 == 0 { return value }
                shift += 7
                if shift > 63 { throw PBError.overflow }
            }
            throw PBError.malformed
        }

        while i < end {
            let tag = try readVarint(&i)
            let number = Int(tag >> 3)
            let wire = Int(tag & 0x07)
            var field = PBField(number: number, wireType: wire)
            switch wire {
            case 0:
                field.varint = try readVarint(&i)
            case 2:
                let len = Int(try readVarint(&i))
                guard len >= 0, i + len <= end else { throw PBError.malformed }
                field.data = buf.subdata(in: i..<(i + len))
                i = i + len
            case 1: // fixed64
                guard i + 8 <= end else { throw PBError.malformed }
                i = i + 8
            case 5: // fixed32
                guard i + 4 <= end else { throw PBError.malformed }
                i = i + 4
            default:
                throw PBError.malformed
            }
            out.append(field)
        }
        return out
    }
}
