import Foundation
import Metal

/// Turns messages from the MacBook into a picture until the connection ends.
final class DisplaySession {
    private let connection: Connection
    private let panel: Panel
    private let renderer: PanelRenderer
    private let power: PanelPower
    private let onFirstPicture: () -> Void

    private var buffer: MTLBuffer?
    private var uploads: [PanelRenderer.Upload] = []
    private var filled = 0
    private var hasPicture = false
    private var player: SpeakerPlayer?
    private var camera: CameraCapture?

    init(
        connection: Connection, panel: Panel, renderer: PanelRenderer, power: PanelPower,
        onFirstPicture: @escaping () -> Void
    ) {
        self.connection = connection
        self.panel = panel
        self.renderer = renderer
        self.power = power
        self.onFirstPicture = onFirstPicture
        renderer.removePointer()
    }

    deinit {
        buffer.map(renderer.pool.give)
    }

    func run() throws {
        let heartbeat = Heartbeat(connection)
        try withExtendedLifetime(heartbeat) {
            while true { try handle(connection.receiveHeader()) }
        }
    }

    private func handle(_ message: MessageHeader) throws {
        switch MessageKind(rawValue: message.kind) {
        case .tiles: try receiveTiles(message)
        case .present: present(tag: message.tag)
        case .pointerMoved: movePointer(to: CGPoint(x: Int(message.a), y: Int(message.b)))
        case .pointerHidden: movePointer(to: nil)
        case .pointerImage: try receivePointerImage(message)
        case .brightness: PanelBrightness.set(Float(bitPattern: message.a))
        case .sleepPanel: power.sleepScreen()
        case .wakePanel: power.wakeScreen()
        case .startSound: startSound(sampleRate: Double(message.a))
        case .sound: try playSound(message)
        case .stopSound: player = nil
        case .volume: player?.setLevel(.init(volume: Float(bitPattern: message.a), isMuted: message.b != 0))
        case .startCamera: startCamera()
        case .stopCamera: camera = nil
        case .ping: break
        case .stop: throw ConnectionError.closed
        default: throw ConnectionError.unexpectedMessage
        }
    }

    private func receiveTiles(_ message: MessageHeader) throws {
        let area = BlockRect(origin: message.a, size: message.b)
        guard panel.blocks.contains(area), Int(message.length) == area.byteCount else {
            throw ConnectionError.unexpectedMessage
        }
        let buffer = buffer ?? renderer.pool.take()
        self.buffer = buffer
        guard filled + area.byteCount <= buffer.length else { throw ConnectionError.oversized }
        try connection.receive(into: UnsafeMutableRawBufferPointer(
            start: buffer.contents() + filled, count: area.byteCount
        ))
        uploads.append(.init(area: area, offset: filled))
        filled += area.byteCount
    }

    private func present(tag: UInt32) {
        guard let buffer else { return }
        renderer.draw(uploads, from: buffer) { [connection] wait in
            try? connection.send(.done, tag: tag, a: UInt32(wait * 1_000_000))
        }
        self.buffer = nil
        uploads = []
        filled = 0
        guard !hasPicture else { return }
        hasPicture = true
        onFirstPicture()
    }

    private func startSound(sampleRate: Double) {
        player = nil
        do {
            player = try SpeakerPlayer(sampleRate: sampleRate)
        } catch {
            Log.session.error("can't play sound: \(String(describing: error), privacy: .public)")
        }
    }

    private func playSound(_ message: MessageHeader) throws {
        let sound = try connection.receivePayload(of: message)
        guard sound.count.isMultiple(of: MemoryLayout<StereoFrame>.stride) else { throw ConnectionError.unexpectedMessage }
        player?.play(sound)
    }

    private func startCamera() {
        do {
            camera = try CameraCapture(connection: connection)
        } catch {
            Log.session.error("can't use the camera: \(String(describing: error), privacy: .public)")
        }
    }

    private func movePointer(to position: CGPoint?) {
        renderer.updatePointer { $0.position = position }
    }

    private func receivePointerImage(_ message: MessageHeader) throws {
        let width = Int(message.a >> 16), height = Int(message.a & 0xFFFF)
        let sides = 1...PointerSprite.maxSide
        guard sides ~= width, sides ~= height, Int(message.length) == width * height * 4 else {
            throw ConnectionError.unexpectedMessage
        }
        let pixels = try connection.receivePayload(of: message, limit: width * height * 4)
        let hotSpot = CGPoint(x: Int(message.b >> 16), y: Int(message.b & 0xFFFF))
        renderer.updatePointer { [device = renderer.device] in
            $0.setImage(pixels, width: width, height: height, hotSpot: hotSpot, device: device)
        }
    }
}
