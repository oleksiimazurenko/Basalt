import SwiftUI
import AppKit

struct MonitorLogView: View {
    let entityKey: String
    @Environment(MonitorService.self) private var monitorService
    @Environment(AppState.self) private var appState
    @State private var selectedSources: Set<MonitorSource> = Set(MonitorSource.allCases)
    @State private var analyzeHovered = false
    @State private var clearHovered = false

    private var lang: AILanguage { appState.aiLanguage }

    private var session: MonitorSession? {
        monitorService.sessions[entityKey]
    }

    private var filteredEntries: [MonitorLogEntry] {
        guard let session else { return [] }
        return session.entries.filter { selectedSources.contains($0.source) }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            // Header
            HStack(spacing: 8) {
                Image(systemName: "waveform.path.ecg")
                    .foregroundStyle(.cyan)
                Text(L10n.t(L10n.monitoringLogs, lang))
                    .font(.headline)

                if let session, !session.entries.isEmpty {
                    Text("\(session.entries.count) \(L10n.t(L10n.entries, lang))")
                        .font(.system(size: 10, weight: .medium, design: .monospaced))
                        .padding(.horizontal, 6)
                        .padding(.vertical, 2)
                        .background(Color.cyan.opacity(0.15))
                        .foregroundStyle(.cyan)
                        .clipShape(RoundedRectangle(cornerRadius: 4))
                }

                Spacer()

                // Analyze button
                if let session, session.entries.count >= 5 {
                    Button {
                        monitorService.analyzeLogEntries(entityKey: entityKey, appState: appState)
                    } label: {
                        HStack(spacing: 4) {
                            Image(systemName: "sparkles")
                                .font(.system(size: 10))
                            Text(L10n.t(L10n.analyzeLogs, lang))
                                .font(.system(size: 11, weight: .medium))
                        }
                        .foregroundStyle(analyzeHovered ? .white : .purple)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 4)
                        .background(analyzeHovered ? Color.purple.opacity(0.6) : Color.purple.opacity(0.12))
                        .clipShape(RoundedRectangle(cornerRadius: 6))
                    }
                    .buttonStyle(.plain)
                    .onHover { hovering in
                        withAnimation(.easeInOut(duration: 0.15)) { analyzeHovered = hovering }
                        if hovering { NSCursor.pointingHand.push() } else { NSCursor.pop() }
                    }
                }

                // Clear button
                if let session, !session.entries.isEmpty {
                    Button {
                        monitorService.clearLogs(entityKey: entityKey)
                    } label: {
                        HStack(spacing: 4) {
                            Image(systemName: "trash")
                                .font(.system(size: 10))
                            Text(L10n.t(L10n.clearCache, lang))
                                .font(.system(size: 11, weight: .medium))
                        }
                        .foregroundStyle(clearHovered ? .white : .red)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 4)
                        .background(clearHovered ? Color.red.opacity(0.6) : Color.red.opacity(0.12))
                        .clipShape(RoundedRectangle(cornerRadius: 6))
                    }
                    .buttonStyle(.plain)
                    .onHover { hovering in
                        withAnimation(.easeInOut(duration: 0.15)) { clearHovered = hovering }
                        if hovering { NSCursor.pointingHand.push() } else { NSCursor.pop() }
                    }
                }
            }

            // Filter pills
            filterPills

            // AI analysis results (if available)
            let monitorEntityKey = "monitor:\(entityKey)"
            if appState.isAnalyzed(monitorEntityKey) {
                let analysisBlocks = [
                    AIAnalysisBlock(
                        id: "monitor_summary", titleKey: L10n.purpose,
                        icon: "doc.text.magnifyingglass", color: .blue,
                        prompt: ""
                    ),
                    AIAnalysisBlock(
                        id: "monitor_security", titleKey: L10n.safetyAssessment,
                        icon: "shield.checkered", color: .green,
                        prompt: ""
                    ),
                ]
                AIReportView(entityKey: monitorEntityKey, blocks: analysisBlocks, manualStart: true)
            }

            // Log entries
            if filteredEntries.isEmpty {
                HStack {
                    Image(systemName: "text.alignleft")
                        .foregroundStyle(.secondary)
                    Text(L10n.t(L10n.noLogsYet, lang))
                        .font(.system(size: 12))
                        .foregroundStyle(.secondary)
                }
                .frame(maxWidth: .infinity, alignment: .center)
                .padding(.vertical, 20)
            } else {
                ScrollViewReader { proxy in
                    ScrollView {
                        LazyVStack(alignment: .leading, spacing: 2) {
                            ForEach(filteredEntries) { entry in
                                logEntryRow(entry)
                                    .id(entry.id)
                            }
                        }
                        .padding(8)
                    }
                    .frame(maxHeight: 300)
                    .background(Color.black.opacity(0.3))
                    .clipShape(RoundedRectangle(cornerRadius: 8))
                    .onChange(of: filteredEntries.count) {
                        if let last = filteredEntries.last {
                            withAnimation(.easeOut(duration: 0.2)) {
                                proxy.scrollTo(last.id, anchor: .bottom)
                            }
                        }
                    }
                }
            }
        }
    }

    // MARK: - Filter Pills

    private var filterPills: some View {
        HStack(spacing: 4) {
            ForEach(MonitorSource.allCases) { source in
                let isActive = selectedSources.contains(source)
                let sourceCount = session?.entries.filter { $0.source == source }.count ?? 0

                if sourceCount > 0 {
                    Button {
                        if isActive {
                            selectedSources.remove(source)
                        } else {
                            selectedSources.insert(source)
                        }
                    } label: {
                        HStack(spacing: 3) {
                            Text(source.label)
                                .font(.system(size: 10, weight: isActive ? .bold : .medium))
                            Text("\(sourceCount)")
                                .font(.system(size: 9, design: .monospaced))
                        }
                        .foregroundStyle(isActive ? .primary : .tertiary)
                        .padding(.horizontal, 7)
                        .padding(.vertical, 3)
                        .background(isActive ? sourceColor(source).opacity(0.15) : Color.white.opacity(0.04))
                        .clipShape(RoundedRectangle(cornerRadius: 5))
                        .overlay(
                            RoundedRectangle(cornerRadius: 5)
                                .strokeBorder(isActive ? sourceColor(source).opacity(0.3) : Color.clear, lineWidth: 1)
                        )
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }

    // MARK: - Log Entry Row

    private func logEntryRow(_ entry: MonitorLogEntry) -> some View {
        HStack(alignment: .top, spacing: 6) {
            // Timestamp
            Text(timeFormatter.string(from: entry.timestamp))
                .font(.system(size: 10, design: .monospaced))
                .foregroundStyle(.secondary)
                .frame(width: 65, alignment: .leading)

            // Source badge
            Text(entry.source.label)
                .font(.system(size: 9, weight: .medium))
                .padding(.horizontal, 4)
                .padding(.vertical, 1)
                .background(sourceColor(entry.source).opacity(0.2))
                .foregroundStyle(sourceColor(entry.source))
                .clipShape(RoundedRectangle(cornerRadius: 3))

            // Content
            Text(entry.content)
                .font(.system(size: 11, design: .monospaced))
                .foregroundStyle(.primary.opacity(0.85))
                .lineLimit(3)
                .textSelection(.enabled)
        }
        .padding(.vertical, 1)
    }

    // MARK: - Helpers

    private func sourceColor(_ source: MonitorSource) -> Color {
        switch source {
        case .unifiedLog: .cyan
        case .openFiles: .blue
        case .networkActivity: .green
        case .processInfo: .orange
        case .cronExecution: .purple
        case .brewInfo: .brown
        }
    }

    private var timeFormatter: DateFormatter {
        let f = DateFormatter()
        f.dateFormat = "HH:mm:ss"
        return f
    }
}
