import CoreGraphics
import Foundation
import os

/// Sends everything but the picture, off the main thread so a stalled cable can't freeze the app.
final class ControlChannel: Sendable {
    private enum Pointer {
        case at(CGPoint), hidden
    }

    private let connection: Connection
    private let queue = DispatchQueue(label: "control", qos: .userInteractive)
    private let pending = OSAllocatedUnfairLock<Pointer?>(initialState: nil)

    init(connection: Connection) {
        self.connection = connection
    }

    /// Only the latest position is sent if several arrive at once.
    func movePointer(to pixel: CGPoint?) {
        let pointer = pixel.map(Pointer.at) ?? .hidden
        let isScheduled = pending.withLock { pending in
            defer { pending = pointer }
            return pending != nil
        }
        guard !isScheduled else { return }
        queue.async { [self] in
            guard let pointer = pending.withLock({ pending in defer { pending = nil }; return pending }) else { return }
            switch pointer {
            case let .at(point): try? connection.send(.pointerMoved, a: UInt32(point.x), b: UInt32(point.y))
            case .hidden: try? connection.send(.pointerHidden)
            }
        }
    }

    func setPointerImage(_ image: PointerImage) {
        queue.async { [connection] in
            image.pixels.withUnsafeBytes {
                try? connection.send(.pointerImage, a: image.shape.packedSize, b: image.shape.packedHotSpot, payload: $0)
            }
        }
    }

    func setBrightness(_ value: Float) {
        queue.async { [connection] in try? connection.send(.brightness, a: value.bitPattern) }
    }

    func startSound(sampleRate: Double) {
        queue.async { [connection] in try? connection.send(.startSound, a: UInt32(sampleRate)) }
    }

    func stopSound() {
        queue.async { [connection] in try? connection.send(.stopSound) }
    }

    func setLevel(_ level: OutputDevice.Level) {
        queue.async { [connection] in try? connection.send(.volume, a: level.volume.bitPattern, b: level.isMuted ? 1 : 0) }
    }

    func setCamera(isOn: Bool) {
        queue.async { [connection] in try? connection.send(isOn ? .startCamera : .stopCamera) }
    }

    func setMicrophone(isOn: Bool) {
        queue.async { [connection] in try? connection.send(isOn ? .startMicrophone : .stopMicrophone) }
    }

    func setPanelAwake(_ isAwake: Bool) {
        queue.async { [connection] in try? connection.send(isAwake ? .wakePanel : .sleepPanel) }
    }

    /// Tells the iMac first, so it doesn't wait for this Mac to come back.
    func disconnect() {
        queue.async { [connection] in
            try? connection.send(.stop)
            connection.cancel()
        }
    }
}
