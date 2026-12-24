import AppKit

/// A space above the lock screen, so the picture stays visible when this Mac locks.
@MainActor
enum LockScreenSpace {
    private typealias Connect = @convention(c) () -> Int32
    private typealias Create = @convention(c) (Int32, Int32, Int32) -> UInt64
    private typealias SetLevel = @convention(c) (Int32, UInt64, Int32) -> Int32
    private typealias Show = @convention(c) (Int32, CFArray) -> Int32
    private typealias AddWindows = @convention(c) (Int32, UInt64, CFArray, Int32) -> Int32

    /// The lock screen itself is at 300.
    private static let level: Int32 = 400
    private static let everyOtherSpace: Int32 = 7

    private static let connection = privateSymbol("SLSMainConnectionID", in: "SkyLight", as: Connect.self)?() ?? 0
    private static let addWindows = privateSymbol(
        "SLSSpaceAddWindowsAndRemoveFromSpaces", in: "SkyLight", as: AddWindows.self
    )
    private static let space: UInt64? = {
        guard let create = privateSymbol("SLSSpaceCreate", in: "SkyLight", as: Create.self),
              let setLevel = privateSymbol("SLSSpaceSetAbsoluteLevel", in: "SkyLight", as: SetLevel.self),
              let show = privateSymbol("SLSShowSpaces", in: "SkyLight", as: Show.self)
        else { return nil }
        let space = create(connection, 1, 0)
        _ = setLevel(connection, space, level)
        _ = show(connection, [space] as CFArray)
        return space
    }()

    static func add(_ window: NSWindow) {
        guard let space else { return }
        _ = addWindows?(connection, space, [window.windowNumber] as CFArray, everyOtherSpace)
    }
}
