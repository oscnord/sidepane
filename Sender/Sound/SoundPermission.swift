import Foundation

/// macOS has no public way to ask for System Audio Recording, and only delivers silence without it.
enum SoundPermission {
    private typealias Request = @convention(c) (CFString, CFDictionary?, @escaping @convention(block) (Bool) -> Void) -> Void

    static func request() async -> Bool {
        guard let request = privateSymbol("TCCAccessRequest", in: "TCC", as: Request.self) else { return true }
        return await withCheckedContinuation { continuation in
            request("kTCCServiceAudioCapture" as CFString, nil) { continuation.resume(returning: $0) }
        }
    }
}
