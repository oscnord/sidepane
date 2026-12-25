import SwiftUI

struct MenuView: View {
    @Bindable var controller: SessionController

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            ConnectionRow(controller: controller)
            if controller.isShowing {
                BrightnessSlider(value: $controller.brightness)
                Toggle("Play Sound on iMac", isOn: $controller.playsSound)
                if let display = controller.display { MainDisplayToggle(display: display) }
            }
            if let problem = controller.problem {
                Label(problem, systemImage: "exclamationmark.triangle")
                    .font(.callout)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Divider()
            SettingsRows()
        }
        .padding(14)
        .frame(width: 290)
    }
}

private struct ConnectionRow: View {
    let controller: SessionController

    var body: some View {
        HStack {
            VStack(alignment: .leading, spacing: 2) {
                Text(title).font(.headline)
                TimelineView(.periodic(from: .now, by: 1)) { _ in
                    Text(detail).font(.callout).foregroundStyle(.secondary).monospacedDigit()
                }
            }
            Spacer()
            switch controller.phase {
            case .searching: EmptyView()
            case let .found(service): Button("Connect") { controller.connect(to: service) }
            case .connecting: ProgressView().controlSize(.small)
            case .showing: Button("Disconnect") { controller.disconnect() }
            }
        }
    }

    private var title: String {
        switch controller.phase {
        case .searching: controller.awaitedName.map { "Waiting for \($0)" } ?? "No iMac Found"
        case let .found(service): service.name
        case let .connecting(name), let .showing(name): name
        }
    }

    private var detail: String {
        switch controller.phase {
        case .searching where ThunderboltCable.hasSignal: "Open Sidepane Display on the iMac"
        case .searching where controller.awaitedName != nil: "No signal on the cable. Connects by itself when it's back."
        case .searching: "Connect the Thunderbolt cable"
        case .found: "Ready"
        case .connecting: "Connecting…"
        case .showing: controller.stats.map { "\($0.framesPerSecond) fps, \($0.milliseconds) ms" } ?? "Connected"
        }
    }
}

private struct BrightnessSlider: View {
    @Binding var value: Float

    var body: some View {
        Slider(value: $value) {
            Text("Brightness")
        } minimumValueLabel: {
            Image(systemName: "sun.min")
        } maximumValueLabel: {
            Image(systemName: "sun.max")
        }
        .labelsHidden()
    }
}

private struct MainDisplayToggle: View {
    let display: VirtualDisplay
    @State private var isMain = false

    var body: some View {
        Toggle("Use as Main Display", isOn: $isMain)
            .onChange(of: isMain) { display.setMain($1) }
            .onAppear { isMain = display.isMain }
    }
}

private struct SettingsRows: View {
    @State private var opensAtLogin = OpenAtLogin.isOn
    @State private var hasBrightnessKeys = BrightnessKeys.isAllowed
    @AppStorage(DebugLog.key) private var keepsDebugLog = false

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Toggle("Open at Login", isOn: $opensAtLogin)
                .onChange(of: opensAtLogin) { OpenAtLogin.set($1) }
            Toggle("Keep a Debug Log", isOn: $keepsDebugLog)
                .onChange(of: keepsDebugLog) { Log.started() }
            if !hasBrightnessKeys {
                Button("Allow Brightness Keys…") { BrightnessKeys.requestAccess() }
            }
            HStack {
                Button("About Sidepane") { AboutPanel.show() }
                Spacer()
                Button("Quit Sidepane") { NSApp.terminate(nil) }
            }
        }
        .onAppear {
            opensAtLogin = OpenAtLogin.isOn
            hasBrightnessKeys = BrightnessKeys.isAllowed
        }
    }
}
