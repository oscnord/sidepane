import ServiceManagement

enum OpenAtLogin {
    static var isOn: Bool {
        SMAppService.mainApp.status == .enabled
    }

    static func set(_ on: Bool) {
        do {
            try on ? SMAppService.mainApp.register() : SMAppService.mainApp.unregister()
        } catch {
            Log.session.error("open at login: \(error.localizedDescription)")
        }
    }
}
