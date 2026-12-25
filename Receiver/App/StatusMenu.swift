import AppKit

@MainActor
final class StatusMenu: NSObject, NSMenuDelegate {
    var peer: Peer?

    private let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)

    override init() {
        super.init()
        item.button?.image = .panes(isShowing: true)
        let menu = NSMenu()
        menu.delegate = self
        item.menu = menu
    }

    func menuNeedsUpdate(_ menu: NSMenu) {
        menu.removeAllItems()
        menu.addItem(withTitle: statusTitle, action: nil, keyEquivalent: "")
        menu.addItem(.separator())
        if let trusted = TrustedPeer.current {
            add("Forget \(trusted.name)", #selector(forget), to: menu)
        }
        add("Open at Login", #selector(toggleOpenAtLogin), to: menu).state = OpenAtLogin.isOn ? .on : .off
        add("Show Before Login", #selector(toggleLoginScreen), to: menu).state = LoginScreen.isInstalled ? .on : .off
        add("Keep a Debug Log", #selector(toggleDebugLog), to: menu).state = DebugLog.isOn ? .on : .off
        add("About Sidepane Display", #selector(showAbout), to: menu)
        add("Quit Sidepane Display", #selector(quit), to: menu)
    }

    private var statusTitle: String {
        peer.map { "Showing \($0.name)" } ?? "Waiting for a MacBook"
    }

    @discardableResult
    private func add(_ title: String, _ action: Selector, to menu: NSMenu) -> NSMenuItem {
        let item = menu.addItem(withTitle: title, action: action, keyEquivalent: "")
        item.target = self
        return item
    }

    @objc private func forget() {
        TrustedPeer.forget()
    }

    @objc private func toggleOpenAtLogin() {
        OpenAtLogin.set(!OpenAtLogin.isOn)
    }

    @objc private func toggleLoginScreen() {
        LoginScreen.setInstalled(!LoginScreen.isInstalled)
    }

    @objc private func toggleDebugLog() {
        UserDefaults.standard.set(!DebugLog.isOn, forKey: DebugLog.key)
        Log.started()
    }

    @objc private func showAbout() {
        AboutPanel.show()
    }

    @objc private func quit() {
        NSApp.terminate(nil)
    }
}
