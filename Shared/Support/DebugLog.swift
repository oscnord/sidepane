import Foundation

/// Keeps the latest events in ~/Library/Logs, to look into a problem after it happened. Off until switched on in the menu.
enum DebugLog {
    static let key = "keepsDebugLog"

    /// The full file replaces the one before it, so there are never more than two.
    private static let limit = 5 << 20
    private static let folder = URL.libraryDirectory.appending(path: "Logs")
    private static let file = folder.appending(path: "\(ProcessInfo.processInfo.processName).log").path(percentEncoded: false)
    private static let olderFile = folder.appending(path: "\(ProcessInfo.processInfo.processName).old.log").path(percentEncoded: false)
    private static let queue = DispatchQueue(label: "debug log", qos: .utility)
    private static let time = Date.ISO8601FormatStyle(dateTimeSeparator: .space, includingFractionalSeconds: true, timeZone: .current)

    static var isOn: Bool { UserDefaults.standard.bool(forKey: key) }

    static func write(_ text: String) {
        guard isOn else { return }
        let line = "\(Date.now.formatted(time)) \(text)\n"
        queue.async { append(line) }
    }

    private static func append(_ line: String) {
        guard let stream = fopen(file, "a") else { return }
        fputs(line, stream)
        let isFull = ftell(stream) > limit
        fclose(stream)
        if isFull { rename(file, olderFile) }
    }
}
