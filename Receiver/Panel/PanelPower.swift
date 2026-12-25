import Foundation
import IOKit.pwr_mgt

/// Keeps this Mac reachable, and its screen awake while it is a monitor.
final class PanelPower {
    private let systemAwake = PowerAssertion(kIOPMAssertionTypePreventUserIdleSystemSleep)
    private var screenAwake: PowerAssertion?
    private var secondWake: DispatchWorkItem?

    func wakeScreen() {
        screenAwake = PowerAssertion(kIOPMAssertionTypePreventUserIdleDisplaySleep)
        UserActivity.declare()
        secondWake?.cancel()
        // macOS ignores a wake while the screen is still going to sleep.
        let secondWake = DispatchWorkItem(block: UserActivity.declare)
        DispatchQueue.global().asyncAfter(deadline: .now() + 1.5, execute: secondWake)
        self.secondWake = secondWake
    }

    func letScreenSleep() {
        screenAwake = nil
        secondWake?.cancel()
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
