import CoreGraphics

/// This Mac's own pointer, which has no use while the MacBook's is on screen.
@MainActor
enum OwnPointer {
    private typealias SetProperty = @convention(c) (Int32, Int32, CFString, CFTypeRef) -> Int32

    /// Without this only the active app can hide the pointer, which is never us on the lock screen.
    private static let allowedInBackground: Void = {
        let setProperty = privateSymbol("SLSSetConnectionProperty", in: "SkyLight", as: SetProperty.self)
        _ = setProperty?(SkyLight.connection, SkyLight.connection, "SetsCursorInBackground" as CFString, kCFBooleanTrue)
    }()

    static func hide() {
        _ = allowedInBackground
        // Hiding twice would take showing twice to undo.
        show()
        CGDisplayHideCursor(CGMainDisplayID())
    }

    static func show() {
        CGDisplayShowCursor(CGMainDisplayID())
    }
}
