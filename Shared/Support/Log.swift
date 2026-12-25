import Foundation
import os

/// What happens in the app, for macOS's own log and the debug log. Never put names or addresses in it.
enum Log {
    private static let logger = Logger(subsystem: "io.github.oscnord.sidepane", category: "session")

    static func started() {
        let version = Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "?"
        info("started, version \(version), macOS \(ProcessInfo.processInfo.operatingSystemVersionString)")
    }

    static func debug(_ text: String) { write(text, level: .debug) }
    static func info(_ text: String) { write(text, level: .info) }
    static func error(_ text: String) { write(text, level: .error) }

    private static func write(_ text: String, level: OSLogType) {
        logger.log(level: level, "\(text, privacy: .public)")
        DebugLog.write(text)
    }
}
