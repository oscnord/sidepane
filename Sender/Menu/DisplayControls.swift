import SwiftUI

struct DisplayControls: View {
    @Bindable var controller: SessionController

    var body: some View {
        VStack(spacing: 0) {
            SymbolRow(symbol: "sun.max") {
                Slider(value: $controller.brightness) { Text("Brightness") }.labelsHidden().controlSize(.small)
            }
            if let display = controller.display {
                SymbolRow(symbol: "menubar.dock.rectangle") { MainDisplayToggle(display: display) }
            }
            SymbolRow(symbol: controller.playsSound ? "speaker.wave.2" : "speaker.slash") {
                RowToggle(title: "Play sound on iMac", isOn: $controller.playsSound)
            }
            if let problem = controller.problem { ProblemRow(problem: problem, isBlocking: false) }
        }
        .padding(.vertical, 6)
    }
}

private struct SymbolRow<Content: View>: View {
    let symbol: String
    @ViewBuilder let content: Content

    var body: some View {
        HStack(spacing: 10) {
            Image(systemName: symbol)
                .font(.system(size: 14))
                .foregroundStyle(.quiet)
                .frame(width: 32)
                .accessibilityHidden(true)
            content
        }
        .padding(.horizontal, 16)
        .frame(height: 32)
    }
}

private struct MainDisplayToggle: View {
    let display: VirtualDisplay
    @State private var isMain = false

    var body: some View {
        RowToggle(title: "Use as main display", isOn: $isMain)
            .onChange(of: isMain) { display.setMain($1) }
            .onAppear { isMain = display.isMain }
            .onReceive(NotificationCenter.default.publisher(for: NSApplication.didChangeScreenParametersNotification)) { _ in
                isMain = display.isMain
            }
    }
}
