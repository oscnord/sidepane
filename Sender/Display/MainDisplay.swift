import CoreGraphics

extension VirtualDisplay {
    var isMain: Bool { CGDisplayIsMain(id) != 0 }

    /// Moves the menu bar and Dock here, or back to this Mac's own screen. macOS remembers the choice.
    func setMain(_ isMain: Bool) {
        guard isMain != self.isMain else { return }
        let displays = CGDirectDisplayID.active
        let own = displays.first { CGDisplayIsBuiltin($0) != 0 } ?? displays.first { $0 != id }
        guard let main = isMain ? id : own else { return }
        displays.arrange(around: main)
    }
}

private extension CGDirectDisplayID {
    static var active: [CGDirectDisplayID] {
        var displays = [CGDirectDisplayID](repeating: 0, count: 16)
        var count: UInt32 = 0
        CGGetActiveDisplayList(UInt32(displays.count), &displays, &count)
        return Array(displays.prefix(Int(count)))
    }
}

private extension [CGDirectDisplayID] {
    /// The main display is the one at the origin, so all of them move by the same distance.
    func arrange(around main: CGDirectDisplayID) {
        let origin = CGDisplayBounds(main).origin
        var configuration: CGDisplayConfigRef?
        guard CGBeginDisplayConfiguration(&configuration) == .success else { return }
        for display in self {
            let position = CGDisplayBounds(display).origin
            CGConfigureDisplayOrigin(configuration, display, Int32(position.x - origin.x), Int32(position.y - origin.y))
        }
        CGCompleteDisplayConfiguration(configuration, .permanently)
    }
}
