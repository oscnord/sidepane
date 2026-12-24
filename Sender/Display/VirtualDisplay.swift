import CoreGraphics
import Foundation

/// An extra display that macOS treats like a connected monitor for as long as this object lives.
@MainActor
final class VirtualDisplay {
    enum Failure: Error { case unavailable }

    let id: CGDirectDisplayID
    let panel: Panel
    private let display: CGVirtualDisplay

    init(panel: Panel, peer: Peer) throws {
        let descriptor = CGVirtualDisplayDescriptor()
        descriptor.queue = .main
        descriptor.name = peer.name
        descriptor.maxPixelsWide = UInt32(panel.pixelsWide)
        descriptor.maxPixelsHigh = UInt32(panel.pixelsHigh)
        descriptor.sizeInMillimeters = CGSize(width: panel.millimetersWide, height: panel.millimetersHigh)
        descriptor.vendorID = 0x5350
        descriptor.productID = 1
        descriptor.serialNum = peer.id.displaySerial
        descriptor.useDisplayP3()

        let settings = CGVirtualDisplaySettings()
        settings.hiDPI = 1
        settings.modes = [
            CGVirtualDisplayMode(width: UInt32(panel.pixelsWide / 2), height: UInt32(panel.pixelsHigh / 2), refreshRate: 60),
        ]
        guard let display = CGVirtualDisplay(descriptor: descriptor), display.apply(settings) else {
            throw Failure.unavailable
        }
        self.display = display
        self.panel = panel
        id = display.displayID
    }

    var pixelsPerPoint: CGFloat {
        CGFloat(panel.pixelsWide) / CGDisplayBounds(id).width
    }

    /// The pixel under a point in global coordinates, or nil when it's on another display.
    func pixel(at point: CGPoint) -> CGPoint? {
        let bounds = CGDisplayBounds(id)
        guard bounds.contains(point) else { return nil }
        return CGPoint(x: (point.x - bounds.minX) * pixelsPerPoint, y: (point.y - bounds.minY) * pixelsPerPoint)
    }
}

private extension CGVirtualDisplayDescriptor {
    func useDisplayP3() {
        redPrimary = CGPoint(x: 0.680, y: 0.320)
        greenPrimary = CGPoint(x: 0.265, y: 0.690)
        bluePrimary = CGPoint(x: 0.150, y: 0.060)
        whitePoint = CGPoint(x: 0.3127, y: 0.3290)
    }
}

private extension UUID {
    /// Stable per iMac, so macOS remembers where the display was arranged.
    var displaySerial: UInt32 {
        withUnsafeBytes(of: uuid) { $0.loadUnaligned(as: UInt32.self) }
    }
}
