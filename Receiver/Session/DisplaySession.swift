import Foundation

/// Turns messages from the MacBook into a picture until the connection ends.
final class DisplaySession {
    private let connection: Connection
    private let panel: Panel
    private let renderer: PanelRenderer
    private let power: PanelPower
    private let onFirstPicture: () -> Void

    /// What has arrived of the next picture.
    private var upload: Upload?
    private var hasPicture = false
    private var player: SpeakerPlayer?
    private var camera: CameraCapture?
    private var microphone: MicrophoneCapture?

    init(
        connection: Connection, panel: Panel, renderer: PanelRenderer, power: PanelPower,
        onFirstPicture: @escaping () -> Void
    ) {
        self.connection = connection
        self.panel = panel
        self.renderer = renderer
        self.power = power
        self.onFirstPicture = onFirstPicture
        renderer.forgetPointer()
    }

    deinit {
        upload.map(renderer.discard)
    }

    /// Returns when the MacBook disconnects, and throws when the connection is lost.
    func run() throws {
        let heartbeat = Heartbeat(connection)
        try withExtendedLifetime(heartbeat) {
            while true {
                let message = try connection.receiveHeader()
                guard message.kind != MessageKind.stop.rawValue else { return }
                try handle(message)
            }
        }
    }

    private func handle(_ message: MessageHeader) throws {
        switch MessageKind(rawValue: message.kind) {
        case .tiles: try receiveTiles(message)
        case .present: present(tag: message.tag)
        case .pointerMoved: renderer.movePointer(to: CGPoint(x: Int(message.a), y: Int(message.b)))
        case .pointerHidden: renderer.movePointer(to: nil)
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
        case .startMicrophone: startMicrophone()
        case .stopMicrophone: microphone = nil
        case .ping: break
        default: throw ConnectionError.unexpectedMessage
        }
    }

    private func receiveTiles(_ message: MessageHeader) throws {
        let area = BlockRect(origin: message.a, size: message.b)
        guard panel.blocks.contains(area), Int(message.length) == area.byteCount else {
            throw ConnectionError.unexpectedMessage
        }
        var upload = upload ?? renderer.makeUpload()
        let room = upload.add(area)
        self.upload = upload
        guard let room else { throw ConnectionError.oversized }
        try connection.receive(into: room)
    }

    private func present(tag: UInt32) {
        guard let upload else { return }
        self.upload = nil
        renderer.draw(upload) { [connection] wait in
            try? connection.send(.done, tag: tag, a: UInt32(wait * 1_000_000))
        }
        guard !hasPicture else { return }
        hasPicture = true
        Log.info("first picture")
        onFirstPicture()
    }

    private func startSound(sampleRate: Double) {
        player = nil
        do {
            player = try SpeakerPlayer(sampleRate: sampleRate)
        } catch {
            Log.error("can't play sound: \(error)")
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
            Log.error("can't use the camera: \(error)")
        }
    }

    private func startMicrophone() {
        do {
            microphone = try MicrophoneCapture(connection: connection)
        } catch {
            Log.error("can't use the microphone: \(error)")
        }
    }

    private func receivePointerImage(_ message: MessageHeader) throws {
        guard let shape = PointerShape(size: message.a, hotSpot: message.b), Int(message.length) == shape.byteCount else {
            throw ConnectionError.unexpectedMessage
        }
        let pixels = try connection.receivePayload(of: message, limit: shape.byteCount)
        renderer.setPointerImage(pixels, shape: shape)
    }
}
