import CIOAVService
import CoreGraphics
import Foundation
import IOKit

/// Represents an Apple Silicon IOAVService handle bound to an external DisplayPort/USB-C display.
public final class DDCDisplayHandle: @unchecked Sendable {
    public let avService: BKIOAVService
    public let vendorID: UInt32?
    public let productID: UInt32?
    public let serialNumber: UInt32?
    public let productName: String?
    public let registryLocation: String?

    init(
        avService: BKIOAVService,
        vendorID: UInt32?,
        productID: UInt32?,
        serialNumber: UInt32?,
        productName: String?,
        registryLocation: String?
    ) {
        self.avService = avService
        self.vendorID = vendorID
        self.productID = productID
        self.serialNumber = serialNumber
        self.productName = productName
        self.registryLocation = registryLocation
    }

    deinit {
        // CFTypeRef is ARC-managed in Swift when bridged from CoreFoundation return values,
        // so no manual CFRelease is needed here.
    }
}

/// Discovers Apple Silicon external `DCPAVServiceProxy` nodes and sends coalesced DDC/CI VCP commands.
public final class DDCController {
    private let ioQueue = DispatchQueue(label: "com.brightkey.ddc.io", qos: .userInitiated)
    private let lock = NSLock()

    /// Pending coalesced hardware write per display ID.
    private var pendingWrites: [CGDirectDisplayID: (handle: DDCDisplayHandle, value: UInt16)] = [:]
    private var scheduledWorkItems: [CGDirectDisplayID: DispatchWorkItem] = [:]

    /// Minimum interval between consecutive DDC I2C writes to the same monitor (seconds).
    private let writeThrottleInterval: TimeInterval = 0.035

    public init() {}

    public var isSupportedPlatform: Bool {
        BKIOAVServiceIsAvailable()
    }

    /// Discovers all external Apple Silicon `DCPAVServiceProxy` services and pairs them with `CGDirectDisplayID`s.
    public func discoverServices(for externalDisplayIDs: [CGDirectDisplayID]) -> [CGDirectDisplayID: DDCDisplayHandle] {
        guard BKIOAVServiceIsAvailable(), !externalDisplayIDs.isEmpty else {
            return [:]
        }

        let discovered = enumerateExternalAVServices()
        guard !discovered.isEmpty else { return [:] }

        var matched: [CGDirectDisplayID: DDCDisplayHandle] = [:]
        var usedIndices = Set<Int>()

        // Pass 1: Match by exact (vendorID, productID, serialNumber) when serial != 0
        for displayID in externalDisplayIDs {
            let cgVendor = CGDisplayVendorNumber(displayID)
            let cgModel = CGDisplayModelNumber(displayID)
            let cgSerial = CGDisplaySerialNumber(displayID)

            if let idx = discovered.indices.first(where: { i in
                guard !usedIndices.contains(i) else { return false }
                let h = discovered[i]
                return h.vendorID == cgVendor
                    && h.productID == cgModel
                    && cgSerial != 0
                    && h.serialNumber == cgSerial
            }) {
                matched[displayID] = discovered[idx]
                usedIndices.insert(idx)
            }
        }

        // Pass 2: Match remaining displays by (vendorID, productID)
        for displayID in externalDisplayIDs where matched[displayID] == nil {
            let cgVendor = CGDisplayVendorNumber(displayID)
            let cgModel = CGDisplayModelNumber(displayID)

            if let idx = discovered.indices.first(where: { i in
                guard !usedIndices.contains(i) else { return false }
                let h = discovered[i]
                return h.vendorID == cgVendor && h.productID == cgModel
            }) {
                matched[displayID] = discovered[idx]
                usedIndices.insert(idx)
            }
        }

        // Pass 3: Single-display fallback (common when a Thunderbolt dock strips or remaps EDID attributes)
        let unmatchedDisplays = externalDisplayIDs.filter { matched[$0] == nil }
        let unmatchedHandles = discovered.indices.filter { !usedIndices.contains($0) }.map { discovered[$0] }
        if unmatchedDisplays.count == 1, let soleHandle = unmatchedHandles.first {
            matched[unmatchedDisplays[0]] = soleHandle
        }

        return matched
    }

    /// Reads current and max hardware luminance (VCP 0x10) synchronously on the DDC queue.
    public func readBrightness(handle: DDCDisplayHandle, completion: @escaping @Sendable (DDCProtocol.VCPReadResult?) -> Void) {
        ioQueue.async {
            let result = Self.performReadVCP(handle: handle, code: DDCProtocol.vcpLuminance)
            completion(result)
        }
    }

    /// Schedules a coalesced, non-blocking DDC/CI brightness write for a display.
    public func writeBrightness(
        displayID: CGDirectDisplayID,
        handle: DDCDisplayHandle,
        vcpValue: UInt16,
        onResult: (@Sendable (Bool) -> Void)? = nil
    ) {
        lock.lock()
        pendingWrites[displayID] = (handle: handle, value: vcpValue)
        if scheduledWorkItems[displayID] != nil {
            // Already scheduled; it will pick up the latest pendingWrites[displayID] value.
            lock.unlock()
            return
        }

        let workItem = DispatchWorkItem { [weak self] in
            guard let self else { return }
            self.lock.lock()
            let job = self.pendingWrites.removeValue(forKey: displayID)
            self.scheduledWorkItems.removeValue(forKey: displayID)
            self.lock.unlock()

            guard let job else { return }
            let ok = Self.performWriteVCP(handle: job.handle, code: DDCProtocol.vcpLuminance, value: job.value)
            onResult?(ok)
        }
        scheduledWorkItems[displayID] = workItem
        lock.unlock()

        ioQueue.asyncAfter(deadline: .now() + writeThrottleInterval, execute: workItem)
    }

    // MARK: - Low-Level I2C Operations

    private static func performReadVCP(handle: DDCDisplayHandle, code: UInt8) -> DDCProtocol.VCPReadResult? {
        let request = DDCProtocol.encodeGetVCP(code: code)
        var reply = [UInt8](repeating: 0, count: DDCProtocol.replyBufferLength)

        for _ in 0..<3 {
            let writeStatus = request.withUnsafeBytes { rawBuf in
                BKIOAVServiceWriteI2C(
                    handle.avService,
                    DDCProtocol.i2cChipAddress,
                    DDCProtocol.hostDataAddress,
                    rawBuf.baseAddress!,
                    UInt32(request.count)
                )
            }
            guard writeStatus == KERN_SUCCESS else {
                usleep(20_000)
                continue
            }

            // DDC/CI spec requires >=40ms wait before reading VCP reply
            usleep(45_000)

            let readStatus = reply.withUnsafeMutableBytes { rawBuf in
                BKIOAVServiceReadI2C(
                    handle.avService,
                    DDCProtocol.i2cChipAddress,
                    0x00,
                    rawBuf.baseAddress!,
                    UInt32(DDCProtocol.replyBufferLength)
                )
            }
            if readStatus == KERN_SUCCESS, let parsed = DDCProtocol.decodeGetVCPReply(reply, expectedCode: code) {
                return parsed
            }
            usleep(20_000)
        }
        return nil
    }

    private static func performWriteVCP(handle: DDCDisplayHandle, code: UInt8, value: UInt16) -> Bool {
        let packet = DDCProtocol.encodeSetVCP(code: code, value: value)
        var anySuccess = false

        // On Apple Silicon DisplayPort/Thunderbolt docks, sending the VCP write twice with a brief pause
        // significantly improves reliability when monitors wake from idle I2C state.
        for attempt in 0..<2 {
            let status = packet.withUnsafeBytes { rawBuf in
                BKIOAVServiceWriteI2C(
                    handle.avService,
                    DDCProtocol.i2cChipAddress,
                    DDCProtocol.hostDataAddress,
                    rawBuf.baseAddress!,
                    UInt32(packet.count)
                )
            }
            if status == KERN_SUCCESS {
                anySuccess = true
            }
            if attempt == 0 {
                usleep(10_000)
            }
        }
        return anySuccess
    }

    // MARK: - IOKit DCPAVServiceProxy Discovery

    private func enumerateExternalAVServices() -> [DDCDisplayHandle] {
        var results: [DDCDisplayHandle] = []
        var iterator: io_iterator_t = 0

        let matching = IOServiceMatching("DCPAVServiceProxy")
        guard IOServiceGetMatchingServices(kIOMainPortDefault, matching, &iterator) == KERN_SUCCESS else {
            return results
        }
        defer { IOObjectRelease(iterator) }

        var service = IOIteratorNext(iterator)
        while service != 0 {
            defer {
                IOObjectRelease(service)
                service = IOIteratorNext(iterator)
            }

            let location = readStringProperty(service, key: "Location")
            // Skip internal/embedded display proxies (e.g. MacBook built-in eDP)
            if let location, location.caseInsensitiveCompare("Embedded") == .orderedSame {
                continue
            }

            guard let avService = BKIOAVServiceCreateWithService(service)?.takeRetainedValue() else {
                continue
            }

            let attrs = extractDisplayAttributes(from: service)
            results.append(
                DDCDisplayHandle(
                    avService: avService,
                    vendorID: attrs.vendorID,
                    productID: attrs.productID,
                    serialNumber: attrs.serialNumber,
                    productName: attrs.productName,
                    registryLocation: location
                )
            )
        }

        // Fallback: if no specific external proxy yielded a handle, try default IOAVServiceCreate
        if results.isEmpty, let fallback = BKIOAVServiceCreateDefault()?.takeRetainedValue() {
            results.append(
                DDCDisplayHandle(
                    avService: fallback,
                    vendorID: nil,
                    productID: nil,
                    serialNumber: nil,
                    productName: nil,
                    registryLocation: "External"
                )
            )
        }

        return results
    }

    private struct ExtractedAttributes {
        var vendorID: UInt32?
        var productID: UInt32?
        var serialNumber: UInt32?
        var productName: String?
    }

    /// Walks up the IORegistry parent chain from `DCPAVServiceProxy` to find `DisplayAttributes` or `EDID`.
    private func extractDisplayAttributes(from startService: io_service_t) -> ExtractedAttributes {
        var current: io_registry_entry_t = startService
        IOObjectRetain(current)

        for _ in 0..<6 {
            if let dict = IORegistryEntryCreateCFProperty(current, "DisplayAttributes" as CFString, kCFAllocatorDefault, 0)?.takeRetainedValue() as? [String: Any],
               let productAttrs = dict["ProductAttributes"] as? [String: Any] {
                var attrs = ExtractedAttributes()
                if let legacyVendor = productAttrs["LegacyManufacturerID"] as? NSNumber {
                    attrs.vendorID = legacyVendor.uint32Value
                }
                if let productID = productAttrs["ProductID"] as? NSNumber {
                    attrs.productID = productID.uint32Value
                }
                if let serial = productAttrs["SerialNumber"] as? NSNumber {
                    attrs.serialNumber = serial.uint32Value
                }
                if let name = productAttrs["ProductName"] as? String {
                    attrs.productName = name
                }
                IOObjectRelease(current)
                return attrs
            }

            var parent: io_registry_entry_t = 0
            let kr = IORegistryEntryGetParentEntry(current, kIOServicePlane, &parent)
            IOObjectRelease(current)
            guard kr == KERN_SUCCESS, parent != 0 else { break }
            current = parent
        }

        return ExtractedAttributes()
    }

    private func readStringProperty(_ service: io_service_t, key: String) -> String? {
        guard let prop = IORegistryEntryCreateCFProperty(service, key as CFString, kCFAllocatorDefault, 0)?.takeRetainedValue() else {
            return nil
        }
        return prop as? String
    }
}
