import SwiftUI
import AppKit

struct MonitorButton: View {
    let entityKey: String
    let displayName: String
    let capability: MonitorCapability
    let lang: AILanguage
    var resolvePID: (() async -> Int32?)? = nil
    var processName: String? = nil
    var cronCommand: String? = nil
    var brewPackageName: String? = nil
    var brewIsCask: Bool = false

    @Environment(MonitorService.self) private var monitorService
    @Environment(AppState.self) private var appState
    @State private var isLoading = false
    @State private var hovered = false

    var body: some View {
        switch capability {
        case .fullMonitoring, .limitedMonitoring:
            streamButton
        case .logOnly:
            fetchLogsButton
        case .infoOnly:
            fetchInfoButton
        case .unavailable:
            unavailableLabel
        }
    }

    // MARK: - Stream monitoring (start/stop toggle)

    private var isActive: Bool {
        monitorService.isMonitoring(entityKey)
    }

    private var streamButton: some View {
        Button {
            guard !isLoading else { return }
            if isActive {
                monitorService.stopMonitoring(entityKey: entityKey)
            } else {
                isLoading = true
                Task {
                    let pid = await resolvePID?()
                    monitorService.startMonitoring(
                        entityKey: entityKey,
                        displayName: displayName,
                        pid: pid,
                        processName: processName
                    )
                    isLoading = false
                }
            }
        } label: {
            HStack(spacing: 5) {
                if isLoading {
                    ProgressView()
                        .controlSize(.small)
                } else {
                    Image(systemName: isActive ? "stop.circle.fill" : "waveform.circle.fill")
                        .font(.system(size: 11))
                }
                Text(isActive
                     ? L10n.t(L10n.stopMonitoring, lang)
                     : L10n.t(L10n.startMonitoring, lang))
                    .font(.system(size: 12, weight: .medium))
            }
            .foregroundStyle(hovered ? .white : (isActive ? .red : .cyan))
            .padding(.horizontal, 10)
            .padding(.vertical, 6)
            .background(hovered
                ? (isActive ? Color.red.opacity(0.8) : Color.cyan.opacity(0.8))
                : (isActive ? Color.red.opacity(0.12) : Color.cyan.opacity(0.12)))
            .clipShape(RoundedRectangle(cornerRadius: 8))
        }
        .buttonStyle(.plain)
        .disabled(isLoading)
        .onHover { hovering in
            withAnimation(.easeInOut(duration: 0.15)) { hovered = hovering }
            if hovering { NSCursor.pointingHand.push() } else { NSCursor.pop() }
        }
    }

    // MARK: - Fetch Logs (CronJob)

    private var fetchLogsButton: some View {
        Button {
            guard !isLoading else { return }
            isLoading = true
            Task {
                await monitorService.fetchCronLogs(
                    entityKey: entityKey,
                    displayName: displayName,
                    command: cronCommand ?? ""
                )
                isLoading = false
            }
        } label: {
            HStack(spacing: 5) {
                if isLoading {
                    ProgressView()
                        .controlSize(.small)
                } else {
                    Image(systemName: "doc.text.magnifyingglass")
                        .font(.system(size: 11))
                }
                Text(L10n.t(L10n.fetchLogs, lang))
                    .font(.system(size: 12, weight: .medium))
            }
            .foregroundStyle(hovered ? .white : .cyan)
            .padding(.horizontal, 10)
            .padding(.vertical, 6)
            .background(hovered ? Color.cyan.opacity(0.8) : Color.cyan.opacity(0.12))
            .clipShape(RoundedRectangle(cornerRadius: 8))
        }
        .buttonStyle(.plain)
        .disabled(isLoading)
        .onHover { hovering in
            withAnimation(.easeInOut(duration: 0.15)) { hovered = hovering }
            if hovering { NSCursor.pointingHand.push() } else { NSCursor.pop() }
        }
    }

    // MARK: - Fetch Info (BrewPackage)

    private var fetchInfoButton: some View {
        Button {
            guard !isLoading else { return }
            isLoading = true
            Task {
                await monitorService.fetchBrewInfo(
                    entityKey: entityKey,
                    displayName: displayName,
                    packageName: brewPackageName ?? "",
                    isCask: brewIsCask
                )
                isLoading = false
            }
        } label: {
            HStack(spacing: 5) {
                if isLoading {
                    ProgressView()
                        .controlSize(.small)
                } else {
                    Image(systemName: "info.circle.fill")
                        .font(.system(size: 11))
                }
                Text(L10n.t(L10n.fetchInfo, lang))
                    .font(.system(size: 12, weight: .medium))
            }
            .foregroundStyle(hovered ? .white : .cyan)
            .padding(.horizontal, 10)
            .padding(.vertical, 6)
            .background(hovered ? Color.cyan.opacity(0.8) : Color.cyan.opacity(0.12))
            .clipShape(RoundedRectangle(cornerRadius: 8))
        }
        .buttonStyle(.plain)
        .disabled(isLoading)
        .onHover { hovering in
            withAnimation(.easeInOut(duration: 0.15)) { hovered = hovering }
            if hovering { NSCursor.pointingHand.push() } else { NSCursor.pop() }
        }
    }

    // MARK: - Unavailable

    private var unavailableLabel: some View {
        HStack(spacing: 5) {
            Image(systemName: "waveform.slash")
                .font(.system(size: 11))
            Text(L10n.t(L10n.monitoringUnavailable, lang))
                .font(.system(size: 12, weight: .medium))
        }
        .foregroundStyle(.secondary)
        .padding(.horizontal, 10)
        .padding(.vertical, 6)
        .background(Color.white.opacity(0.04))
        .clipShape(RoundedRectangle(cornerRadius: 8))
    }
}
