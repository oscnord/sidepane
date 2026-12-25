import IOKit.pwr_mgt
import os

enum UserActivity {
    /// Used again every time, because macOS otherwise adds another assertion that lasts for minutes.
    private static let assertion = OSAllocatedUnfairLock(initialState: IOPMAssertionID(kIOPMNullAssertionID))

    /// Wakes this Mac and its screens, as pressing a key does.
    static func declare() {
        assertion.withLock { _ = IOPMAssertionDeclareUserActivity("Sidepane" as CFString, kIOPMUserActiveLocal, &$0) }
    }
}
