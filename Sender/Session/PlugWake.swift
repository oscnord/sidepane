import Foundation
import IOKit

enum PlugWake {
    /// True for a while after plugging in a cable woke this Mac. With the lid closed, macOS goes back to sleep after a few seconds.
    static var isRecent: Bool {
        reason.contains("USB-C_plug") && Date.now.timeIntervalSince(time) < 30
    }

    private static var reason: String {
        let power = IOServiceGetMatchingService(kIOMainPortDefault, IOServiceMatching("IOPMrootDomain"))
        defer { IOObjectRelease(power) }
        let reason = IORegistryEntryCreateCFProperty(power, "Wake Reason" as CFString, nil, 0)
        return reason?.takeRetainedValue() as? String ?? ""
    }

    private static var time: Date {
        var time = timeval()
        var size = MemoryLayout<timeval>.size
        sysctlbyname("kern.waketime", &time, &size, nil, 0)
        return Date(timeIntervalSince1970: Double(time.tv_sec))
    }
}
