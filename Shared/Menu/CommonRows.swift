import SwiftUI

struct OpenAtLoginRow: View {
    @State private var isOn = OpenAtLogin.isOn

    var body: some View {
        SettingRow(title: "Open at login", isOn: $isOn).onChange(of: isOn) { OpenAtLogin.set($1) }
    }
}

struct DebugLogRow: View {
    @AppStorage(DebugLog.key) private var isOn = false

    var body: some View {
        SettingRow(title: "Keep a debug log", isOn: $isOn).onChange(of: isOn) { Log.started() }
    }
}

struct AboutAndQuitRows: View {
    private let app = ProcessInfo.processInfo.processName

    var body: some View {
        ActionRow(title: "About \(app)") { AboutPanel.show() }
        ActionRow(title: "Quit \(app)", shortcut: "⌘Q") { NSApp.terminate(nil) }.keyboardShortcut("q")
    }
}
