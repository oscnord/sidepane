import IOKit.pwr_mgt

enum UserActivity {
    /// Wakes this Mac and its screens, as pressing a key does.
    static func declare() {
        var assertion = IOPMAssertionID()
        IOPMAssertionDeclareUserActivity("Sidepane" as CFString, kIOPMUserActiveLocal, &assertion)
    }
}
