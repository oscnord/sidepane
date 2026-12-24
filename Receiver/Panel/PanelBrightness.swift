import CoreGraphics

enum PanelBrightness {
    private typealias Getter = @convention(c) (CGDirectDisplayID, UnsafeMutablePointer<Float>) -> Int32
    private typealias Setter = @convention(c) (CGDirectDisplayID, Float) -> Int32

    private static let getter = privateSymbol("DisplayServicesGetBrightness", in: "DisplayServices", as: Getter.self)
    private static let setter = privateSymbol("DisplayServicesSetBrightness", in: "DisplayServices", as: Setter.self)

    static var current: Float? {
        var value: Float = 0
        guard let getter, getter(CGMainDisplayID(), &value) == 0 else { return nil }
        return value
    }

    static func set(_ value: Float) {
        guard value.isFinite else { return }
        _ = setter?(CGMainDisplayID(), min(max(value, 0), 1))
    }
}
