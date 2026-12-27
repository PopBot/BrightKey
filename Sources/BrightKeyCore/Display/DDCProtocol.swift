import Foundation

/// Pure DDC/CI packet encoding and decoding for VCP commands (defaulting to VCP 0x10 Luminance).
public enum DDCProtocol {
    public static let i2cChipAddress: UInt32 = 0x37
    public static let hostDataAddress: UInt32 = 0x51
    public static let vcpLuminance: UInt8 = 0x10
    public static let replyHeaderAddress: UInt8 = 0x6E
    public static let replyBufferLength: Int = 12

    public struct VCPReadResult: Equatable, Sendable {
        public let currentValue: UInt16
        public let maxValue: UInt16

        public init(currentValue: UInt16, maxValue: UInt16) {
            self.currentValue = currentValue
            self.maxValue = maxValue
        }

        public var normalized: Double {
            guard maxValue > 0 else { return 0.5 }
            return min(max(Double(currentValue) / Double(maxValue), 0.0), 1.0)
        }
    }

    /// Computes the DDC/CI XOR checksum for a write packet.
    /// Per MCCS/DDC-CI spec: XOR of (chipAddress << 1), dataAddress, and all payload bytes before checksum.
    public static func writeChecksum(
        chipAddress: UInt32 = i2cChipAddress,
        dataAddress: UInt32 = hostDataAddress,
        payload: [UInt8]
    ) -> UInt8 {
        var xor: UInt8 = UInt8((chipAddress << 1) & 0xFF) ^ UInt8(dataAddress & 0xFF)
        for byte in payload {
            xor ^= byte
        }
        return xor
    }

    /// Encodes a DDC/CI VCP Set packet (`0x03`) for the given VCP code and 16-bit value.
    public static func encodeSetVCP(code: UInt8 = vcpLuminance, value: UInt16) -> [UInt8] {
        let high = UInt8((value >> 8) & 0xFF)
        let low = UInt8(value & 0xFF)
        let body: [UInt8] = [0x84, 0x03, code, high, low]
        return body + [writeChecksum(payload: body)]
    }

    /// Encodes a DDC/CI VCP Get packet (`0x01`) for the given VCP code.
    public static func encodeGetVCP(code: UInt8 = vcpLuminance) -> [UInt8] {
        let body: [UInt8] = [0x82, 0x01, code]
        return body + [writeChecksum(payload: body)]
    }

    /// Parses a 12-byte DDC/CI VCP Feature Reply (`0x02`).
    /// Expected layout: [0x6E, 0x88, 0x02, resultCode(0x00), vcpCode, vcpType, maxH, maxL, curH, curL, checksum, ...]
    public static func decodeGetVCPReply(_ bytes: [UInt8], expectedCode: UInt8 = vcpLuminance) -> VCPReadResult? {
        guard bytes.count >= 11 else { return nil }
        guard bytes[0] == replyHeaderAddress else { return nil }
        guard bytes[2] == 0x02 else { return nil } // VCP Feature Reply opcode
        guard bytes[3] == 0x00 else { return nil } // Result code 0 = No Error
        guard bytes[4] == expectedCode else { return nil }

        // Verify reply checksum: XOR of host read address (0x50) and bytes[0..9]
        var expectedChecksum: UInt8 = 0x50
        for i in 0..<10 {
            expectedChecksum ^= bytes[i]
        }
        guard bytes[10] == expectedChecksum else { return nil }

        let maxVal = (UInt16(bytes[6]) << 8) | UInt16(bytes[7])
        let curVal = (UInt16(bytes[8]) << 8) | UInt16(bytes[9])
        guard maxVal > 0 else { return nil }
        return VCPReadResult(currentValue: min(curVal, maxVal), maxValue: maxVal)
    }
}
