import SwiftUI

/// The switch says what the user wants, the line under the name what is happening.
struct MenuHeader: View {
    @Bindable var controller: SessionController

    var body: some View {
        TimelineView(.periodic(from: .now, by: 1)) { _ in
            TitleRow(mark: mark, title: controller.displayName ?? "No iMac Found", detail: detail) {
                if let name = controller.displayName {
                    Toggle("Use \(name)", isOn: $controller.isWanted)
                        .labelsHidden()
                        .toggleStyle(.switch)
                        .controlSize(.small)
                }
            }
        }
    }

    private var mark: DisplayMark {
        DisplayMark(isShowing: controller.isShowing, isConnecting: isConnecting)
    }

    /// Between two attempts the iMac is only found.
    private var isConnecting: Bool {
        controller.isWanted && [.found, .connecting].contains(controller.phase)
    }

    private var detail: String {
        switch controller.phase {
        case _ where isConnecting: "Connecting…"
        case .connecting: "Disconnecting…"
        case .showing: controller.isWanted ? "Connected" : "Disconnecting…"
        case .found: controller.isKnown ? "Not Connected" : "Turn on to connect"
        case .searching where controller.isKnown && !controller.isWanted: "Not Connected"
        case .searching where ThunderboltCable.hasSignal: "Open Sidepane Display on the iMac"
        case .searching: controller.isKnown ? "Waiting for the cable" : "Connect the Thunderbolt cable"
        }
    }
}
