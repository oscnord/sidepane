#pragma once

#include <CoreAudio/AudioServerPlugIn.h>
#include <stdbool.h>

#define SAMPLE_RATE 48000
#define CHANNELS 2
/// Also how often the devices report their clock.
#define RING_FRAMES 16384

/// A boolean on the feed. The microphone is only in the list of devices while it is true.
#define SHOW_MICROPHONE 'show'

enum { Microphone = kAudioObjectPlugInObject + 1, MicrophoneStream, Feed, FeedStream, ObjectCount };

static inline bool IsDevice(AudioObjectID object) { return object == Microphone || object == Feed; }

bool MicrophoneIsShown(void);
bool DeviceIsRunning(AudioObjectID device);

/// Without `data` it only tells the size.
OSStatus GetProperty(
    AudioObjectID object, const AudioObjectPropertyAddress *address, UInt32 qualifierSize, const void *qualifier,
    UInt32 capacity, UInt32 *size, void *data
);
