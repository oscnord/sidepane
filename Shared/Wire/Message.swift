enum MessageKind: UInt32 {
    case hello, welcome, refused, ping, stop
    case tiles, present, done
    case pointerMoved, pointerHidden, pointerImage
    case brightness, sleepPanel, wakePanel
    case startSound, sound, stopSound, volume
    case startCamera, stopCamera, cameraFrame
    case startMicrophone, stopMicrophone, microphoneSound
}

struct MessageHeader {
    var kind: UInt32 = 0
    var tag: UInt32 = 0
    var a: UInt32 = 0
    var b: UInt32 = 0
    var length: UInt32 = 0
}

struct Hello: Codable, Sendable {
    static let currentVersion = 1

    var version = currentVersion
    let peer: Peer
}

/// Why the iMac turned a MacBook away.
enum Refusal: UInt32 {
    case pairedWithAnother, otherVersion
}

struct Welcome: Codable, Sendable {
    let peer: Peer
    let panel: Panel
    let brightness: Float?
    /// Nil from versions without sound.
    var playsSound: Bool? = true
    /// Nil from versions without a camera.
    var sendsCamera: Bool? = true
    /// Nil from versions without a microphone.
    var sendsMicrophone: Bool? = true
}

/// The receiving Mac's physical screen.
struct Panel: Codable, Equatable, Sendable {
    let pixelsWide: Int
    let pixelsHigh: Int
    let millimetersWide: Double
    let millimetersHigh: Double

    var blocks: BlockRect {
        BlockRect(x: 0, y: 0, width: (pixelsWide + 3) / 4, height: (pixelsHigh + 3) / 4)
    }
}
