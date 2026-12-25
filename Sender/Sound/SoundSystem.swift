import CoreAudio

/// The part of macOS that knows all sound devices. It starts over when an app replaces its driver, for example.
enum SoundSystem {
    static func onRestart(_ action: @escaping @MainActor @Sendable () -> Void) {
        var address = AudioObjectPropertyAddress(kAudioHardwarePropertyServiceRestarted, scope: kAudioObjectPropertyScopeGlobal)
        AudioObjectAddPropertyListenerBlock(AudioObjectID(kAudioObjectSystemObject), &address, .main) { _, _ in
            MainActor.assumeIsolated(action)
        }
    }
}
