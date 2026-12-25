import CoreAudio
import Foundation

/// Reads or fills the sound of a device, again and again until it is stopped.
struct DeviceCycle {
    enum Failure: Error { case unavailable }

    typealias Handler = @Sendable (_ input: UnsafePointer<AudioBufferList>, _ output: UnsafeMutablePointer<AudioBufferList>) -> Void

    private let device: AudioObjectID
    private let callback: AudioDeviceIOProcID

    init(_ device: AudioObjectID, handler: @escaping Handler) throws {
        var callback: AudioDeviceIOProcID?
        let queue = DispatchQueue(label: "sound", qos: .userInteractive)
        AudioDeviceCreateIOProcIDWithBlock(&callback, device, queue) { _, input, _, output, _ in handler(input, output) }
        guard let callback else { throw Failure.unavailable }
        self.device = device
        self.callback = callback
        guard AudioDeviceStart(device, callback) == noErr else {
            stop()
            throw Failure.unavailable
        }
    }

    /// Waits for sound that is still being handled.
    func stop() {
        AudioDeviceStop(device, callback)
        AudioDeviceDestroyIOProcID(device, callback)
    }
}
