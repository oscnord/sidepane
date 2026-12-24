import SystemConfiguration

enum ThunderboltCable {
    /// True while a Mac on the other end answers.
    static var hasSignal: Bool {
        let link = SCDynamicStoreCopyValue(nil, "State:/Network/Interface/bridge0/Link" as CFString) as? [String: Any]
        return link?["Active"] as? Bool ?? false
    }
}
