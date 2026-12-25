import SwiftUI

/// Only seen while no picture covers the screen.
struct DisplayMenu: View {
    let peer: Peer?
    @State private var timesOpened = 0

    var body: some View {
        DisplayMenuRows(peer: peer)
            .id(timesOpened)
            .frame(width: 300)
            .onReceive(NotificationCenter.default.publisher(for: NSWindow.didBecomeKeyNotification)) { _ in timesOpened += 1 }
    }
}

/// Made anew each time the menu opens, so it always starts from the current state.
private struct DisplayMenuRows: View {
    let peer: Peer?
    @State private var trusted = TrustedPeer.current
    @State private var showsBeforeLogin = LoginScreen.isInstalled

    var body: some View {
        VStack(spacing: 0) {
            TitleRow(mark: DisplayMark(isShowing: peer != nil, isConnecting: false), title: trusted?.name ?? "No MacBook Yet", detail: detail) {}
            MenuDivider().padding(.bottom, 5)
            OpenAtLoginRow()
            SettingRow(title: "Show before login", isOn: $showsBeforeLogin)
                .onChange(of: showsBeforeLogin) { LoginScreen.setInstalled($1) }
            DebugLogRow()
            MenuDivider().padding(.vertical, 5)
            if let trusted {
                ActionRow(title: "Forget \(trusted.name)", action: forget)
            }
            AboutAndQuitRows()
        }
        .padding(.bottom, 8)
    }

    private var detail: String {
        if peer != nil { return "Connected" }
        return trusted == nil ? "Connect one with a Thunderbolt cable" : "Not Connected"
    }

    private func forget() {
        TrustedPeer.forget()
        trusted = nil
    }
}
