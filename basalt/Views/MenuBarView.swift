import SwiftUI

struct MenuBarView: View {
    let monitorService: MonitorService
    let appState: AppState

    @Environment(\.openWindow) private var openWindow

    var body: some View {
        let active = monitorService.activeSessions
        let lang = appState.aiLanguage

        Section {
            Text("\(active.count) \(L10n.t(L10n.activeMonitors, lang))")
                .font(.headline)

            ForEach(active.prefix(5), id: \.key) { item in
                Label(item.session.displayName, systemImage: "waveform.path.ecg")
            }

            if active.count > 5 {
                Text("… +\(active.count - 5)")
                    .foregroundStyle(.secondary)
            }
        }

        Divider()

        Button(L10n.t(L10n.menuBarOpenApp, lang)) {
            openWindow(id: "main")
            NSApplication.shared.activate(ignoringOtherApps: true)
        }
        .keyboardShortcut("o")

        Button(L10n.t(L10n.menuBarStopAll, lang)) {
            monitorService.stopMonitoringAll()
        }
        .keyboardShortcut("s")

        Divider()

        Button(L10n.t(L10n.menuBarQuit, lang)) {
            monitorService.stopMonitoringAll()
            NSApplication.shared.terminate(nil)
        }
        .keyboardShortcut("q")
    }
}
