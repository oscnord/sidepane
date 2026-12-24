import AppKit

/// Reports when this Mac's screens go to sleep and wake up.
@MainActor
final class ScreenSleep {
    private(set) var isAsleep = false
    var onChange: (Bool) -> Void = { _ in }

    init() {
        observe(NSWorkspace.screensDidSleepNotification, isAsleep: true)
        observe(NSWorkspace.screensDidWakeNotification, isAsleep: false)
    }

    private func observe(_ name: Notification.Name, isAsleep: Bool) {
        NSWorkspace.shared.notificationCenter.addObserver(forName: name, object: nil, queue: .main) { [weak self] _ in
            MainActor.assumeIsolated {
                self?.isAsleep = isAsleep
                self?.onChange(isAsleep)
            }
        }
    }
}
