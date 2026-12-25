#include "Driver.h"

#define MICROPHONE_ID CFSTR("io.github.oscnord.sidepane.microphone")
#define FEED_ID CFSTR("io.github.oscnord.sidepane.microphone.feed")

typedef struct {
    UInt32 capacity;
    UInt32 *size;
    void *data;
} Answer;

static const AudioStreamBasicDescription format = {
    .mSampleRate = SAMPLE_RATE,
    .mFormatID = kAudioFormatLinearPCM,
    .mFormatFlags = kAudioFormatFlagsNativeFloatPacked,
    .mBytesPerPacket = CHANNELS * sizeof(Float32),
    .mFramesPerPacket = 1,
    .mBytesPerFrame = CHANNELS * sizeof(Float32),
    .mChannelsPerFrame = CHANNELS,
    .mBitsPerChannel = 8 * sizeof(Float32),
};

/// Gives as many whole items as there is room for.
static OSStatus GiveItems(Answer answer, const void *items, UInt32 itemSize, UInt32 count) {
    *answer.size = itemSize * count;
    if (!answer.data || count == 0) return noErr;
    if (count == 1 && answer.capacity < itemSize) return kAudioHardwareBadPropertySizeError;
    if (*answer.size > answer.capacity) *answer.size = answer.capacity / itemSize * itemSize;
    memcpy(answer.data, items, *answer.size);
    return noErr;
}

static OSStatus GiveNumber(Answer answer, UInt32 value) { return GiveItems(answer, &value, sizeof value, 1); }

/// The caller releases it.
static OSStatus GiveText(Answer answer, CFStringRef text) {
    if (answer.data) CFRetain(text);
    return GiveItems(answer, &text, sizeof text, 1);
}

static OSStatus GetPlugInProperty(const AudioObjectPropertyAddress *address, UInt32 qualifierSize, const void *qualifier, Answer answer) {
    switch (address->mSelector) {
    case kAudioObjectPropertyBaseClass: return GiveNumber(answer, kAudioObjectClassID);
    case kAudioObjectPropertyClass: return GiveNumber(answer, kAudioPlugInClassID);
    case kAudioObjectPropertyOwner: return GiveNumber(answer, kAudioObjectUnknown);
    case kAudioObjectPropertyManufacturer: return GiveText(answer, CFSTR("Sidepane"));
    case kAudioPlugInPropertyResourceBundle: return GiveText(answer, CFSTR(""));
    case kAudioObjectPropertyOwnedObjects:
    case kAudioPlugInPropertyDeviceList: {
        AudioObjectID devices[] = {Feed, Microphone};
        return GiveItems(answer, devices, sizeof devices[0], MicrophoneIsShown() ? 2 : 1);
    }
    case kAudioPlugInPropertyTranslateUIDToDevice: {
        if (!answer.data) return GiveNumber(answer, kAudioObjectUnknown);
        if (qualifierSize != sizeof(CFStringRef) || !qualifier) return kAudioHardwareBadPropertySizeError;
        CFStringRef id = *(const CFStringRef *)qualifier;
        if (CFEqual(id, FEED_ID)) return GiveNumber(answer, Feed);
        return GiveNumber(answer, MicrophoneIsShown() && CFEqual(id, MICROPHONE_ID) ? Microphone : kAudioObjectUnknown);
    }
    default: return kAudioHardwareUnknownPropertyError;
    }
}

static OSStatus GetDeviceProperty(AudioObjectID device, const AudioObjectPropertyAddress *address, Answer answer) {
    bool isMicrophone = device == Microphone;
    AudioObjectPropertyScope ownScope = isMicrophone ? kAudioObjectPropertyScopeInput : kAudioObjectPropertyScopeOutput;
    bool isOwnScope = address->mScope == ownScope || address->mScope == kAudioObjectPropertyScopeGlobal;
    switch (address->mSelector) {
    case kAudioObjectPropertyBaseClass: return GiveNumber(answer, kAudioObjectClassID);
    case kAudioObjectPropertyClass: return GiveNumber(answer, kAudioDeviceClassID);
    case kAudioObjectPropertyOwner: return GiveNumber(answer, kAudioObjectPlugInObject);
    case kAudioObjectPropertyName: return GiveText(answer, isMicrophone ? CFSTR("iMac Microphone") : CFSTR("Sidepane"));
    case kAudioObjectPropertyManufacturer: return GiveText(answer, CFSTR("Sidepane"));
    case kAudioDevicePropertyDeviceUID: return GiveText(answer, isMicrophone ? MICROPHONE_ID : FEED_ID);
    case kAudioDevicePropertyModelUID: return GiveText(answer, MICROPHONE_ID);
    case kAudioDevicePropertyTransportType: return GiveNumber(answer, kAudioDeviceTransportTypeVirtual);
    case kAudioDevicePropertyRelatedDevices: return GiveNumber(answer, device);
    case kAudioDevicePropertyClockDomain: return GiveNumber(answer, 0);
    case kAudioDevicePropertyDeviceIsAlive: return GiveNumber(answer, 1);
    case kAudioDevicePropertyDeviceIsRunning: return GiveNumber(answer, DeviceIsRunning(device));
    case kAudioDevicePropertyDeviceCanBeDefaultDevice: return GiveNumber(answer, isMicrophone && isOwnScope);
    case kAudioDevicePropertyDeviceCanBeDefaultSystemDevice: return GiveNumber(answer, 0);
    case kAudioDevicePropertyIsHidden: return GiveNumber(answer, !isMicrophone);
    case kAudioDevicePropertyLatency:
    case kAudioDevicePropertySafetyOffset: return GiveNumber(answer, 0);
    case kAudioDevicePropertyZeroTimeStampPeriod: return GiveNumber(answer, RING_FRAMES);
    case kAudioObjectPropertyControlList: return GiveItems(answer, NULL, sizeof(AudioObjectID), 0);
    case kAudioObjectPropertyOwnedObjects:
    case kAudioDevicePropertyStreams: {
        AudioObjectID stream = device + 1;
        return GiveItems(answer, &stream, sizeof stream, isOwnScope ? 1 : 0);
    }
    case kAudioDevicePropertyNominalSampleRate: return GiveItems(answer, &format.mSampleRate, sizeof format.mSampleRate, 1);
    case kAudioDevicePropertyAvailableNominalSampleRates: {
        AudioValueRange range = {SAMPLE_RATE, SAMPLE_RATE};
        return GiveItems(answer, &range, sizeof range, 1);
    }
    case kAudioDevicePropertyPreferredChannelsForStereo: {
        UInt32 channels[] = {1, 2};
        return GiveItems(answer, channels, sizeof channels, 1);
    }
    case kAudioObjectPropertyCustomPropertyInfoList: {
        AudioServerPlugInCustomPropertyInfo show = {
            SHOW_MICROPHONE, kAudioServerPlugInCustomPropertyDataTypeCFPropertyList, kAudioServerPlugInCustomPropertyDataTypeNone,
        };
        return GiveItems(answer, &show, sizeof show, isMicrophone ? 0 : 1);
    }
    case SHOW_MICROPHONE: {
        if (isMicrophone) return kAudioHardwareUnknownPropertyError;
        CFBooleanRef isShown = MicrophoneIsShown() ? kCFBooleanTrue : kCFBooleanFalse;
        return GiveItems(answer, &isShown, sizeof isShown, 1);
    }
    default: return kAudioHardwareUnknownPropertyError;
    }
}

static OSStatus GetStreamProperty(AudioObjectID stream, const AudioObjectPropertyAddress *address, Answer answer) {
    bool isInput = stream == MicrophoneStream;
    switch (address->mSelector) {
    case kAudioObjectPropertyBaseClass: return GiveNumber(answer, kAudioObjectClassID);
    case kAudioObjectPropertyClass: return GiveNumber(answer, kAudioStreamClassID);
    case kAudioObjectPropertyOwner: return GiveNumber(answer, stream - 1);
    case kAudioObjectPropertyOwnedObjects: return GiveItems(answer, NULL, sizeof(AudioObjectID), 0);
    case kAudioStreamPropertyIsActive: return GiveNumber(answer, 1);
    case kAudioStreamPropertyDirection: return GiveNumber(answer, isInput);
    case kAudioStreamPropertyTerminalType:
        return GiveNumber(answer, isInput ? kAudioStreamTerminalTypeMicrophone : kAudioStreamTerminalTypeLine);
    case kAudioStreamPropertyStartingChannel: return GiveNumber(answer, 1);
    case kAudioStreamPropertyLatency: return GiveNumber(answer, 0);
    case kAudioStreamPropertyVirtualFormat:
    case kAudioStreamPropertyPhysicalFormat: return GiveItems(answer, &format, sizeof format, 1);
    case kAudioStreamPropertyAvailableVirtualFormats:
    case kAudioStreamPropertyAvailablePhysicalFormats: {
        AudioStreamRangedDescription description = {format, {SAMPLE_RATE, SAMPLE_RATE}};
        return GiveItems(answer, &description, sizeof description, 1);
    }
    default: return kAudioHardwareUnknownPropertyError;
    }
}

OSStatus GetProperty(
    AudioObjectID object, const AudioObjectPropertyAddress *address, UInt32 qualifierSize, const void *qualifier,
    UInt32 capacity, UInt32 *size, void *data
) {
    Answer answer = {capacity, size, data};
    switch (object) {
    case kAudioObjectPlugInObject: return GetPlugInProperty(address, qualifierSize, qualifier, answer);
    case Microphone:
    case Feed: return GetDeviceProperty(object, address, answer);
    case MicrophoneStream:
    case FeedStream: return GetStreamProperty(object, address, answer);
    default: return kAudioHardwareBadObjectError;
    }
}
