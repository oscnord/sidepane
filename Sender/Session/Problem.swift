import Foundation

/// Something only the user can fix, with the page in System Settings when there is one.
struct Problem {
    let text: String
    var settings: URL?

    static let soundNotAllowed = Problem(
        text: "To play sound on the iMac, allow Sidepane to record audio.", settings: privacySettings("Privacy_AudioCapture")
    )
    static let soundNeedsUpdate = Problem(text: "Update Sidepane Display on the iMac to play sound.")
    static let soundFailed = Problem(text: "The sound can't be sent to the iMac.")

    private static func privacySettings(_ page: String) -> URL? {
        URL(string: "x-apple.systempreferences:com.apple.preference.security?\(page)")
    }
}

extension Problem {
    /// Nil when trying again is enough.
    init?(endingSession error: any Error) {
        switch error {
        case ScreenCapture.Failure.notPermitted:
            self.init(text: "To show a picture, allow Sidepane to record the screen.", settings: Self.privacySettings("Privacy_ScreenCapture"))
        case ConnectionError.refused(.pairedWithAnother):
            self.init(text: "The iMac is paired with another Mac. Choose Forget in its menu.")
        case ConnectionError.refused(.otherVersion):
            self.init(text: "Sidepane and Sidepane Display have different versions. Update both.")
        case VirtualDisplay.Failure.unavailable:
            self.init(text: "macOS couldn't create the extra display.")
        default:
            return nil
        }
    }
}
