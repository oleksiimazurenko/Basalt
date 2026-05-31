import SwiftUI

struct CronJobsView: View {
    @Environment(AppState.self) private var appState
    @Environment(MonitorService.self) private var monitorService
    @State private var isSelectMode = false
    @State private var selectedIDs: Set<UUID> = []
    @State private var showBulkConfirm = false
    @State private var showContextConfirm = false
    @State private var contextItem: CronJob?

    private var lang: AILanguage { appState.aiLanguage }
    private let columns = Array(repeating: GridItem(.flexible(), spacing: 12), count: 4)

    var body: some View {
        Group {
            if appState.cronJobs.isEmpty {
                ContentUnavailableView(
                    L10n.t(L10n.noCronJobs, lang),
                    systemImage: "clock",
                    description: Text(L10n.t(L10n.noCronJobsDesc, lang))
                )
            } else {
                ScrollView {
                    VStack(spacing: 12) {
                        filterBar

                        if isSelectMode && !selectedIDs.isEmpty {
                            selectionBar
                        }

                        LazyVGrid(columns: columns, spacing: 12) {
                            ForEach(appState.cronJobs) { item in
                                if isSelectMode {
                                    Button {
                                        if selectedIDs.contains(item.id) {
                                            selectedIDs.remove(item.id)
                                        } else {
                                            selectedIDs.insert(item.id)
                                        }
                                    } label: {
                                        CronJobCard(
                                            item: item,
                                            lang: lang,
                                            isAnalyzed: appState.isAnalyzed("cron:\(item.rawLine)"),
                                            isMonitoring: monitorService.isMonitoring("cron:\(item.rawLine)")
                                        )
                                        .overlay(alignment: .topLeading) {
                                            Image(systemName: selectedIDs.contains(item.id) ? "checkmark.circle.fill" : "circle")
                                                .font(.system(size: 16))
                                                .foregroundStyle(selectedIDs.contains(item.id) ? .blue : .secondary)
                                                .padding(8)
                                        }
                                    }
                                    .buttonStyle(.plain)
                                } else {
                                    NavigationLink(value: item) {
                                        CronJobCard(
                                            item: item,
                                            lang: lang,
                                            isAnalyzed: appState.isAnalyzed("cron:\(item.rawLine)"),
                                            isMonitoring: monitorService.isMonitoring("cron:\(item.rawLine)")
                                        )
                                    }
                                    .buttonStyle(.plain)
                                    .contextMenu {
                                        Button(role: .destructive) {
                                            contextItem = item
                                            showContextConfirm = true
                                        } label: {
                                            Label(L10n.t(L10n.removeCron, lang), systemImage: "trash")
                                        }
                                    }
                                }
                            }
                        }
                    }
                    .padding(12)
                }
            }
        }
        .navigationDestination(for: CronJob.self) { item in
            CronJobDetailView(item: item)
        }
        .alert(L10n.t(L10n.removeCron, lang), isPresented: $showContextConfirm) {
            if let target = contextItem {
                Button(L10n.t(L10n.removeCron, lang), role: .destructive) {
                    Task {
                        _ = await CronService.remove(rawLine: target.rawLine)
                        await appState.loadAll()
                    }
                }
            }
        } message: {
            if let target = contextItem {
                Text(
                    L10n.t(L10n.removeCronConfirm, lang)
                        .replacingOccurrences(of: "%@", with: target.rawLine)
                )
            }
        }
        .alert(L10n.t(L10n.bulkConfirm, lang).replacingOccurrences(of: "%@", with: "\(selectedIDs.count)"), isPresented: $showBulkConfirm) {
            Button(L10n.t(L10n.removeSelected, lang).replacingOccurrences(of: "%@", with: "\(selectedIDs.count)"), role: .destructive) {
                Task {
                    let items = appState.cronJobs.filter { selectedIDs.contains($0.id) }
                    for item in items {
                        _ = await CronService.remove(rawLine: item.rawLine)
                    }
                    await appState.loadAll()
                    selectedIDs.removeAll()
                    isSelectMode = false
                }
            }
        }
    }

    private var filterBar: some View {
        HStack(spacing: 8) {
            selectButton
            Spacer()
        }
    }

    private var selectButton: some View {
        let borderColor: Color = isSelectMode ? .blue.opacity(0.4) : .white.opacity(0.08)
        let bgColor: Color = isSelectMode ? .blue.opacity(0.15) : .white.opacity(0.03)

        return Button {
            isSelectMode.toggle()
            if !isSelectMode { selectedIDs.removeAll() }
        } label: {
            Text(L10n.t(L10n.selectMode, lang))
                .font(.system(size: 12, weight: isSelectMode ? .semibold : .regular))
                .foregroundStyle(isSelectMode ? .blue : .primary)
                .padding(.horizontal, 12)
                .padding(.vertical, 8)
                .background(
                    RoundedRectangle(cornerRadius: 10)
                        .fill(bgColor)
                )
                .overlay(
                    RoundedRectangle(cornerRadius: 10)
                        .strokeBorder(borderColor, lineWidth: 1)
                )
        }
        .buttonStyle(.plain)
    }

    private var selectionBar: some View {
        HStack(spacing: 12) {
            Text("\(selectedIDs.count) selected")
                .font(.system(size: 12, weight: .medium))

            Spacer()

            Button {
                selectedIDs.removeAll()
            } label: {
                Text(L10n.t(L10n.deselectAll, lang))
                    .font(.system(size: 12))
                    .foregroundStyle(.secondary)
            }
            .buttonStyle(.plain)

            Button {
                showBulkConfirm = true
            } label: {
                Text(L10n.t(L10n.removeSelected, lang).replacingOccurrences(of: "%@", with: "\(selectedIDs.count)"))
                    .font(.system(size: 12, weight: .medium))
                    .foregroundStyle(.white)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 6)
                    .background(Color.red.opacity(0.8))
                    .clipShape(RoundedRectangle(cornerRadius: 8))
            }
            .buttonStyle(.plain)
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
        .background(Color.white.opacity(0.03))
        .clipShape(RoundedRectangle(cornerRadius: 10))
        .overlay(
            RoundedRectangle(cornerRadius: 10)
                .strokeBorder(Color.white.opacity(0.08), lineWidth: 1)
        )
    }
}

private struct CronJobCard: View {
    let item: CronJob
    let lang: AILanguage
    let isAnalyzed: Bool
    var isMonitoring: Bool = false

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(item.command)
                .font(.system(size: 13, weight: .semibold))
                .lineLimit(1)

            Spacer(minLength: 0)

            VStack(alignment: .leading, spacing: 6) {
                Text(item.schedule)
                    .font(.system(size: 11, design: .monospaced))
                    .foregroundStyle(.secondary)

                if let date = item.crontabModified {
                    Text(date.formatted(date: .abbreviated, time: .omitted))
                        .font(.system(size: 10))
                        .foregroundStyle(.tertiary)
                }

                TagView(text: L10n.t(L10n.cronJob, lang), color: .cyan)
            }
        }
        .cardStyle(isAnalyzed: isAnalyzed, isMonitoring: isMonitoring)
    }
}
