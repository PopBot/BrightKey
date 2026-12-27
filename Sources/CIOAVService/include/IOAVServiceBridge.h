#ifndef IOAVServiceBridge_h
#define IOAVServiceBridge_h

#include <CoreFoundation/CoreFoundation.h>
#include <IOKit/IOKitLib.h>
#include <stdint.h>
#include <stdbool.h>

#ifdef __cplusplus
extern "C" {
#endif

typedef CFTypeRef BKIOAVServiceRef;

/// Returns true if Apple Silicon IOAVService symbols are available in IOKit.
bool BKIOAVServiceIsAvailable(void);

/// Creates a default IOAVServiceRef (caller must CFRelease).
BKIOAVServiceRef _Nullable BKIOAVServiceCreateDefault(void);

/// Creates an IOAVServiceRef for a specific DCPAVServiceProxy io_service_t (caller must CFRelease).
BKIOAVServiceRef _Nullable BKIOAVServiceCreateWithService(io_service_t service);

/// Performs an I2C write via IOAVServiceWriteI2C. Returns KERN_SUCCESS (0) on success.
IOReturn BKIOAVServiceWriteI2C(
    BKIOAVServiceRef _Nonnull service,
    uint32_t chipAddress,
    uint32_t dataAddress,
    const void * _Nonnull inputBuffer,
    uint32_t inputBufferSize
);

/// Performs an I2C read via IOAVServiceReadI2C. Returns KERN_SUCCESS (0) on success.
IOReturn BKIOAVServiceReadI2C(
    BKIOAVServiceRef _Nonnull service,
    uint32_t chipAddress,
    uint32_t offset,
    void * _Nonnull outputBuffer,
    uint32_t outputBufferSize
);

#ifdef __cplusplus
}
#endif

#endif /* IOAVServiceBridge_h */
