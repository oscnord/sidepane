// A microphone for other apps, and a hidden output device that Sidepane plays the iMac's sound into.

#include <CoreAudio/AudioServerPlugIn.h>
#include <dispatch/dispatch.h>
#include <mach/mach_time.h>
#include <pthread.h>
#include <stdatomic.h>

#include "Driver.h"

static AudioServerPlugInHostRef host;
static double ticksPerFrame;
static atomic_bool isShown;

static pthread_mutex_t running = PTHREAD_MUTEX_INITIALIZER;
static UInt32 runCount[ObjectCount];
static _Atomic UInt64 startTime;

// Both devices share one clock, so a frame has the same time in both.
static Float32 frames[RING_FRAMES][CHANNELS];
static _Atomic SInt64 writtenUntil;

bool MicrophoneIsShown(void) { return isShown; }
bool DeviceIsRunning(AudioObjectID device) { return runCount[device] > 0; }

static OSStatus Initialize(AudioServerPlugInDriverRef driver, AudioServerPlugInHostRef newHost) {
    host = newHost;
    mach_timebase_info_data_t base;
    mach_timebase_info(&base);
    ticksPerFrame = 1e9 * base.denom / base.numer / SAMPLE_RATE;
    return noErr;
}

static OSStatus StartIO(AudioServerPlugInDriverRef driver, AudioObjectID device, UInt32 client) {
    if (!IsDevice(device)) return kAudioHardwareBadObjectError;
    pthread_mutex_lock(&running);
    if (runCount[Microphone] + runCount[Feed] == 0) {
        startTime = mach_absolute_time();
        writtenUntil = 0;
    }
    runCount[device]++;
    pthread_mutex_unlock(&running);
    return noErr;
}

static OSStatus StopIO(AudioServerPlugInDriverRef driver, AudioObjectID device, UInt32 client) {
    if (!IsDevice(device)) return kAudioHardwareBadObjectError;
    pthread_mutex_lock(&running);
    if (runCount[device] > 0) runCount[device]--;
    pthread_mutex_unlock(&running);
    return noErr;
}

static OSStatus GetZeroTimeStamp(
    AudioServerPlugInDriverRef driver, AudioObjectID device, UInt32 client, Float64 *sampleTime, UInt64 *hostTime, UInt64 *seed
) {
    UInt64 start = startTime;
    UInt64 periods = (UInt64)((mach_absolute_time() - start) / (ticksPerFrame * RING_FRAMES));
    *sampleTime = (Float64)(periods * RING_FRAMES);
    *hostTime = start + (UInt64)(*sampleTime * ticksPerFrame);
    *seed = 1;
    return noErr;
}

static OSStatus WillDoIOOperation(
    AudioServerPlugInDriverRef driver, AudioObjectID device, UInt32 client, UInt32 operation, Boolean *willDo, Boolean *inPlace
) {
    *willDo = operation == (device == Microphone ? kAudioServerPlugInIOOperationReadInput : kAudioServerPlugInIOOperationWriteMix);
    *inPlace = true;
    return noErr;
}

static OSStatus DoIOOperation(
    AudioServerPlugInDriverRef driver, AudioObjectID device, AudioObjectID stream, UInt32 client, UInt32 operation,
    UInt32 count, const AudioServerPlugInIOCycleInfo *cycle, void *buffer, void *secondBuffer
) {
    Float32 (*sound)[CHANNELS] = buffer;
    if (operation == kAudioServerPlugInIOOperationWriteMix) {
        SInt64 first = (SInt64)cycle->mOutputTime.mSampleTime, oldest = first - RING_FRAMES;
        // After a pause the ring still holds what was played before it.
        for (SInt64 i = writtenUntil > oldest ? writtenUntil : oldest; i < first; i++) memset(frames[i % RING_FRAMES], 0, sizeof frames[0]);
        for (UInt32 i = 0; i < count; i++) memcpy(frames[(first + i) % RING_FRAMES], sound[i], sizeof sound[i]);
        writtenUntil = first + count;
        return noErr;
    }
    // Anything else in the ring is old, and would play again and again.
    SInt64 first = (SInt64)cycle->mInputTime.mSampleTime, end = writtenUntil;
    for (UInt32 i = 0; i < count; i++) {
        SInt64 frame = first + i;
        bool isNew = frame >= 0 && frame < end && frame >= end - RING_FRAMES;
        if (isNew) memcpy(sound[i], frames[frame % RING_FRAMES], sizeof sound[i]);
        else memset(sound[i], 0, sizeof sound[i]);
    }
    return noErr;
}

static Boolean HasProperty(
    AudioServerPlugInDriverRef driver, AudioObjectID object, pid_t client, const AudioObjectPropertyAddress *address
) {
    UInt32 size;
    return GetProperty(object, address, 0, NULL, 0, &size, NULL) == noErr;
}

static OSStatus IsPropertySettable(
    AudioServerPlugInDriverRef driver, AudioObjectID object, pid_t client, const AudioObjectPropertyAddress *address, Boolean *isSettable
) {
    *isSettable = object == Feed && address->mSelector == SHOW_MICROPHONE;
    return HasProperty(driver, object, client, address) ? noErr : kAudioHardwareUnknownPropertyError;
}

static OSStatus GetPropertyDataSize(
    AudioServerPlugInDriverRef driver, AudioObjectID object, pid_t client, const AudioObjectPropertyAddress *address,
    UInt32 qualifierSize, const void *qualifier, UInt32 *size
) {
    return GetProperty(object, address, qualifierSize, qualifier, 0, size, NULL);
}

static OSStatus GetPropertyData(
    AudioServerPlugInDriverRef driver, AudioObjectID object, pid_t client, const AudioObjectPropertyAddress *address,
    UInt32 qualifierSize, const void *qualifier, UInt32 capacity, UInt32 *size, void *data
) {
    return GetProperty(object, address, qualifierSize, qualifier, capacity, size, data);
}

static OSStatus SetPropertyData(
    AudioServerPlugInDriverRef driver, AudioObjectID object, pid_t client, const AudioObjectPropertyAddress *address,
    UInt32 qualifierSize, const void *qualifier, UInt32 size, const void *data
) {
    if (object != Feed || address->mSelector != SHOW_MICROPHONE) return kAudioHardwareUnsupportedOperationError;
    if (size != sizeof(CFTypeRef)) return kAudioHardwareBadPropertySizeError;
    CFTypeRef value = *(const CFTypeRef *)data;
    if (!value || CFGetTypeID(value) != CFBooleanGetTypeID()) return kAudioHardwareIllegalOperationError;
    isShown = CFBooleanGetValue(value);
    dispatch_async(dispatch_get_global_queue(QOS_CLASS_DEFAULT, 0), ^{
        AudioObjectPropertyAddress list = {kAudioPlugInPropertyDeviceList, kAudioObjectPropertyScopeGlobal, 0};
        host->PropertiesChanged(host, kAudioObjectPlugInObject, 1, &list);
    });
    return noErr;
}

static OSStatus CreateDevice(
    AudioServerPlugInDriverRef driver, CFDictionaryRef description, const AudioServerPlugInClientInfo *client, AudioObjectID *device
) {
    return kAudioHardwareUnsupportedOperationError;
}
static OSStatus DestroyDevice(AudioServerPlugInDriverRef driver, AudioObjectID device) {
    return kAudioHardwareUnsupportedOperationError;
}
static OSStatus ClientChanged(AudioServerPlugInDriverRef driver, AudioObjectID device, const AudioServerPlugInClientInfo *client) {
    return noErr;
}
static OSStatus ConfigurationChange(AudioServerPlugInDriverRef driver, AudioObjectID device, UInt64 action, void *info) {
    return noErr;
}
static OSStatus IOOperationStep(
    AudioServerPlugInDriverRef driver, AudioObjectID device, UInt32 client, UInt32 operation, UInt32 count,
    const AudioServerPlugInIOCycleInfo *cycle
) {
    return noErr;
}

static HRESULT QueryInterface(void *driver, REFIID id, LPVOID *interface);
static ULONG CountReference(void *driver) { return 1; }

static AudioServerPlugInDriverInterface functions = {
    NULL, QueryInterface, CountReference, CountReference, Initialize, CreateDevice, DestroyDevice, ClientChanged, ClientChanged,
    ConfigurationChange, ConfigurationChange, HasProperty, IsPropertySettable, GetPropertyDataSize, GetPropertyData, SetPropertyData,
    StartIO, StopIO, GetZeroTimeStamp, WillDoIOOperation, IOOperationStep, DoIOOperation, IOOperationStep,
};
static AudioServerPlugInDriverInterface *functionsPointer = &functions;

static HRESULT QueryInterface(void *driver, REFIID id, LPVOID *interface) {
    CFUUIDRef wanted = CFUUIDCreateFromUUIDBytes(NULL, id);
    bool isKnown = CFEqual(wanted, IUnknownUUID) || CFEqual(wanted, kAudioServerPlugInDriverInterfaceUUID);
    CFRelease(wanted);
    if (!isKnown) return E_NOINTERFACE;
    *interface = &functionsPointer;
    return S_OK;
}

__attribute__((visibility("default"))) void *CreateMicrophoneDriver(CFAllocatorRef allocator, CFUUIDRef type) {
    return CFEqual(type, kAudioServerPlugInTypeUUID) ? &functionsPointer : NULL;
}
