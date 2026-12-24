import Foundation

/// What the camera extension and the app that feeds it agree on.
enum CameraIdentity {
    static let device = UUID(uuidString: "6B1F0C52-3C0E-4C55-9E0B-6F1D5B7A2E10")!
    static let source = UUID(uuidString: "6B1F0C52-3C0E-4C55-9E0B-6F1D5B7A2E11")!
    static let sink = UUID(uuidString: "6B1F0C52-3C0E-4C55-9E0B-6F1D5B7A2E12")!

    /// "1" while an app is using the camera.
    static let isUsedSelector = "used"

    static let width = 1280
    static let height = 720
    static let framesPerSecond = 30
}
