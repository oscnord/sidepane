import CoreMedia
@preconcurrency import ScreenCaptureKit

/// Delivers every change on a display to the newest frame queue, and keeps running between connections.
final class ScreenCapture: NSObject, @unchecked Sendable {
    enum Failure: Error { case notPermitted, displayMissing }

    private let display: CGDirectDisplayID
    private let panel: Panel
    private let samples = DispatchQueue(label: "capture", qos: .userInteractive)
    @MainActor private var stream: SCStream?
    /// Both are only used on the `samples` queue.
    private var frames: FrameQueue?
    private var latest: CMSampleBuffer?

    init(display: CGDirectDisplayID, panel: Panel) {
        self.display = display
        self.panel = panel
    }

    static func requirePermission() throws {
        guard CGPreflightScreenCaptureAccess() || CGRequestScreenCaptureAccess() else { throw Failure.notPermitted }
    }

    /// Begins with the whole picture, at once if the capture is already running.
    @MainActor
    func deliver(to frames: FrameQueue) async throws {
        samples.async { [self] in
            self.frames = frames
            if let latest { frames.offer(CapturedFrame(sample: latest, time: .now, changed: panel.blocks)) }
        }
        if stream == nil { try await start() }
    }

    @MainActor
    private func start() async throws {
        let filter = try await SCContentFilter(display: Self.display(display), excludingWindows: [])
        let stream = SCStream(filter: filter, configuration: .panel(panel), delegate: self)
        try stream.addStreamOutput(self, type: .screen, sampleHandlerQueue: samples)
        try await stream.startCapture()
        self.stream = stream
    }

    @MainActor
    func stop() {
        stream?.stopCapture { _ in }
        stream = nil
    }

    /// A new display takes a moment to show up.
    private static func display(_ id: CGDirectDisplayID) async throws -> SCDisplay {
        for _ in 0..<40 {
            let content = try await SCShareableContent.excludingDesktopWindows(false, onScreenWindowsOnly: false)
            if let display = content.displays.first(where: { $0.displayID == id }) { return display }
            try await Task.sleep(for: .milliseconds(100))
        }
        throw Failure.displayMissing
    }
}

extension ScreenCapture: SCStreamOutput, SCStreamDelegate {
    func stream(_ stream: SCStream, didOutputSampleBuffer sample: CMSampleBuffer, of type: SCStreamOutputType) {
        guard let info = sample.frameInfo, info[.status] as? Int == SCFrameStatus.complete.rawValue else { return }
        let changed = latest == nil ? panel.blocks : info.changedArea.clamped(to: panel.blocks)
        guard changed.byteCount > 0 else { return }
        latest = sample
        frames?.offer(CapturedFrame(sample: sample, time: .now, changed: changed))
    }

    func stream(_ stream: SCStream, didStopWithError error: any Error) {
        // macOS stops it when the screens go to sleep, and then the sound goes on without a picture.
        let isAsleep = CGDisplayIsAsleep(display) != 0
        if !isAsleep { Log.error("the capture stopped: \(error)") }
        Task { @MainActor in self.stream = nil }
        samples.async { [self] in
            latest = nil
            if !isAsleep { frames?.close() }
        }
    }
}

private extension SCStreamConfiguration {
    static func panel(_ panel: Panel) -> SCStreamConfiguration {
        let configuration = SCStreamConfiguration()
        configuration.width = panel.pixelsWide
        configuration.height = panel.pixelsHigh
        configuration.pixelFormat = kCVPixelFormatType_32BGRA
        configuration.colorSpaceName = CGColorSpace.displayP3
        configuration.minimumFrameInterval = CMTime(value: 1, timescale: 120)
        configuration.queueDepth = 5
        configuration.showsCursor = false
        return configuration
    }
}

private extension CMSampleBuffer {
    var frameInfo: [SCStreamFrameInfo: Any]? {
        (CMSampleBufferGetSampleAttachmentsArray(self, createIfNecessary: false) as? [[SCStreamFrameInfo: Any]])?.first
    }
}

private extension [SCStreamFrameInfo: Any] {
    var changedArea: BlockRect {
        let rects = (self[.dirtyRects] as? [NSDictionary] ?? []).compactMap { CGRect(dictionaryRepresentation: $0) }
        return BlockRect(covering: rects.reduce(CGRect.null) { $0.union($1) }.nonNull)
    }
}

private extension CGRect {
    var nonNull: CGRect { isNull ? .zero : self }
}
