import XCTest
@testable import BrightKeyCore

final class BrightnessModelTests: XCTestCase {
    func testEncodeSetVCPLuminancePacketAndChecksum() {
        // Set VCP 0x10 (Luminance) to 50 (0x0032)
        let packet = DDCProtocol.encodeSetVCP(code: 0x10, value: 50)
        XCTAssertEqual(packet.count, 6)
        XCTAssertEqual(Array(packet.prefix(5)), [0x84, 0x03, 0x10, 0x00, 0x32])
        // Expected checksum: (0x37 << 1) ^ 0x51 ^ 0x84 ^ 0x03 ^ 0x10 ^ 0x00 ^ 0x32
        let expected: UInt8 = 0x6E ^ 0x51 ^ 0x84 ^ 0x03 ^ 0x10 ^ 0x00 ^ 0x32
        XCTAssertEqual(packet[5], expected)
    }

    func testEncodeGetVCPLuminancePacket() {
        let packet = DDCProtocol.encodeGetVCP(code: 0x10)
        XCTAssertEqual(packet.count, 4)
        XCTAssertEqual(Array(packet.prefix(3)), [0x82, 0x01, 0x10])
        let expected: UInt8 = 0x6E ^ 0x51 ^ 0x82 ^ 0x01 ^ 0x10
        XCTAssertEqual(packet[3], expected)
    }

    func testDecodeValidGetVCPReply() {
        // Max = 100 (0x0064), Current = 75 (0x004B)
        var bytes: [UInt8] = [0x6E, 0x88, 0x02, 0x00, 0x10, 0x00, 0x00, 0x64, 0x00, 0x4B, 0x00, 0x00]
        var checksum: UInt8 = 0x50
        for i in 0..<10 { checksum ^= bytes[i] }
        bytes[10] = checksum

        let result = DDCProtocol.decodeGetVCPReply(bytes, expectedCode: 0x10)
        XCTAssertEqual(result, DDCProtocol.VCPReadResult(currentValue: 75, maxValue: 100))
        XCTAssertEqual(result?.normalized ?? -1, 0.75, accuracy: 0.0001)
    }

    func testDecodeRejectsBadChecksum() {
        let bytes: [UInt8] = [0x6E, 0x88, 0x02, 0x00, 0x10, 0x00, 0x00, 0x64, 0x00, 0x4B, 0xFF, 0x00]
        XCTAssertNil(DDCProtocol.decodeGetVCPReply(bytes, expectedCode: 0x10))
    }

    func testCoarseAndFineStepping() {
        let up = BrightnessCurve.step(from: 0.5, direction: 1, fine: false, supportsDDC: true)
        XCTAssertEqual(up, 0.5 + 1.0 / 16.0, accuracy: 0.0001)

        let fineUp = BrightnessCurve.step(from: 0.5, direction: 1, fine: true, supportsDDC: true)
        XCTAssertEqual(fineUp, 0.5 + 1.0 / 64.0, accuracy: 0.0001)
    }

    func testSubZeroDimmingOnDDCDisplay() {
        // Stepping down from 0% enters Sub-Zero Dimming with hardware at 0 and gamma < 1.0
        let sub = BrightnessCurve.step(from: 0.0, direction: -1, fine: false, supportsDDC: true)
        XCTAssertEqual(sub, -1.0 / 16.0, accuracy: 0.0001)

        let out = BrightnessCurve.resolve(level: sub, supportsDDC: true)
        XCTAssertEqual(out.hardwareNormalized, 0.0)
        XCTAssertTrue(out.isSubZero)
        XCTAssertLessThan(out.gammaFactor, 1.0)
        XCTAssertGreaterThan(out.gammaFactor, BrightnessCurve.minimumGammaFactor)

        // Floor never goes below safe minimumGammaFactor (0.15)
        let floorOut = BrightnessCurve.resolve(level: -1.0, supportsDDC: true)
        XCTAssertEqual(floorOut.gammaFactor, BrightnessCurve.minimumGammaFactor, accuracy: 0.0001)
    }

    func testNormalDDCRangeLeavesGammaUntouched() {
        let out = BrightnessCurve.resolve(level: 0.625, supportsDDC: true)
        XCTAssertEqual(out.hardwareNormalized ?? -1, 0.625, accuracy: 0.0001)
        XCTAssertEqual(out.gammaFactor, 1.0, accuracy: 0.0001)
        XCTAssertFalse(out.isSubZero)
    }

    func testSoftwareOnlyDisplayNeverGoesBelowZeroOrFloor() {
        let steppedDown = BrightnessCurve.step(from: 0.0, direction: -1, fine: false, supportsDDC: false)
        XCTAssertEqual(steppedDown, 0.0, accuracy: 0.0001)

        let out = BrightnessCurve.resolve(level: 0.0, supportsDDC: false)
        XCTAssertNil(out.hardwareNormalized)
        XCTAssertFalse(out.isSubZero)
        XCTAssertEqual(out.gammaFactor, BrightnessCurve.minimumGammaFactor, accuracy: 0.0001)
    }
}
