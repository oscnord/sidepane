import Foundation
import IOKit.pwr_mgt

/// Keeps this Mac reachable, and its screen awake while it is a monitor.
final class PanelPower {
    private let systemAwake = PowerAssertion(kIOPMAssertionTypePreventUserIdleSystemSleep)
    private var screenAwake: PowerAssertion?

    func wakeScreen() {
        screenAwake = PowerAssertion(kIOPMAssertionTypePreventUserIdleDisplaySleep)
        var activity = IOPMAssertionID()
        IOPMAssertionDeclareUserActivity("Sidepane" as CFString, kIOPMUserActiveLocal, &activity)
    }

    func letScreenSleep() {
        screenAwake = nil
    }

    func sleepScreen() {
        letScreenSleep()
        Log.info("screen asleep")
        _ = try? Process.run(URL(filePath: "/usr/bin/pmset"), arguments: ["displaysleepnow"])
    }
}

private final class PowerAssertion {
    private var id = IOPMAssertionID()

    init(_ type: String) {
        IOPMAssertionCreateWithName(type as CFString, IOPMAssertionLevel(kIOPMAssertionLevelOn), "Sidepane" as CFString, &id)
    }

    deinit {
        IOPMAssertionRelease(id)
    }
}
