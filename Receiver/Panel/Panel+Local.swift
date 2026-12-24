import CoreGraphics

extension Panel {
    /// The built-in screen at its native resolution, whatever scaling is chosen.
    static func local() -> Panel? {
        let display = CGMainDisplayID()
        let options = [kCGDisplayShowDuplicateLowResolutionModes: true] as CFDictionary
        let modes = CGDisplayCopyAllDisplayModes(display, options) as? [CGDisplayMode] ?? []
        let native = modes.first { $0.ioFlags & UInt32(kDisplayModeNativeFlag) != 0 }
        guard let mode = native ?? CGDisplayCopyDisplayMode(display) else { return nil }
        let size = CGDisplayScreenSize(display)
        return Panel(
            pixelsWide: mode.pixelWidth,
            pixelsHigh: mode.pixelHeight,
            millimetersWide: size.width,
            millimetersHigh: size.height
        )
    }
}
