#include "IOAVServiceBridge.h"
#include <dlfcn.h>
#include <pthread.h>

typedef CFTypeRef (*IOAVServiceCreateFn)(CFAllocatorRef);
typedef CFTypeRef (*IOAVServiceCreateWithServiceFn)(CFAllocatorRef, io_service_t);
typedef IOReturn (*IOAVServiceWriteI2CFn)(CFTypeRef, uint32_t, uint32_t, void *, uint32_t);
typedef IOReturn (*IOAVServiceReadI2CFn)(CFTypeRef, uint32_t, uint32_t, void *, uint32_t);

static pthread_once_t gInitOnce = PTHREAD_ONCE_INIT;
static IOAVServiceCreateFn gCreateFn = NULL;
static IOAVServiceCreateWithServiceFn gCreateWithServiceFn = NULL;
static IOAVServiceWriteI2CFn gWriteI2CFn = NULL;
static IOAVServiceReadI2CFn gReadI2CFn = NULL;

static void BKLoadIOAVServiceSymbols(void) {
    void *handle = dlopen("/System/Library/Frameworks/IOKit.framework/IOKit", RTLD_LAZY);
    if (!handle) {
        handle = RTLD_DEFAULT;
    }
    gCreateFn = (IOAVServiceCreateFn)dlsym(handle, "IOAVServiceCreate");
    gCreateWithServiceFn = (IOAVServiceCreateWithServiceFn)dlsym(handle, "IOAVServiceCreateWithService");
    gWriteI2CFn = (IOAVServiceWriteI2CFn)dlsym(handle, "IOAVServiceWriteI2C");
    gReadI2CFn = (IOAVServiceReadI2CFn)dlsym(handle, "IOAVServiceReadI2C");
}

bool BKIOAVServiceIsAvailable(void) {
    pthread_once(&gInitOnce, BKLoadIOAVServiceSymbols);
    return gCreateWithServiceFn != NULL && gWriteI2CFn != NULL && gReadI2CFn != NULL;
}

BKIOAVServiceRef _Nullable BKIOAVServiceCreateDefault(void) {
    pthread_once(&gInitOnce, BKLoadIOAVServiceSymbols);
    if (!gCreateFn) {
        return NULL;
    }
    return gCreateFn(kCFAllocatorDefault);
}

BKIOAVServiceRef _Nullable BKIOAVServiceCreateWithService(io_service_t service) {
    pthread_once(&gInitOnce, BKLoadIOAVServiceSymbols);
    if (!gCreateWithServiceFn) {
        return NULL;
    }
    return gCreateWithServiceFn(kCFAllocatorDefault, service);
}

IOReturn BKIOAVServiceWriteI2C(
    BKIOAVServiceRef _Nonnull service,
    uint32_t chipAddress,
    uint32_t dataAddress,
    const void * _Nonnull inputBuffer,
    uint32_t inputBufferSize
) {
    pthread_once(&gInitOnce, BKLoadIOAVServiceSymbols);
    if (!gWriteI2CFn) {
        return kIOReturnUnsupported;
    }
    return gWriteI2CFn(service, chipAddress, dataAddress, (void *)inputBuffer, inputBufferSize);
}

IOReturn BKIOAVServiceReadI2C(
    BKIOAVServiceRef _Nonnull service,
    uint32_t chipAddress,
    uint32_t offset,
    void * _Nonnull outputBuffer,
    uint32_t outputBufferSize
) {
    pthread_once(&gInitOnce, BKLoadIOAVServiceSymbols);
    if (!gReadI2CFn) {
        return kIOReturnUnsupported;
    }
    return gReadI2CFn(service, chipAddress, offset, outputBuffer, outputBufferSize);
}
