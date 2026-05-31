import SwiftUI
import AppKit

struct PortDetailView: View {
    let item: ListeningPort
    @Environment(AppState.self) private var appState
    @Environment(MonitorService.self) private var monitorService
    @Environment(\.dismiss) private var dismiss
    @State private var showKillConfirm = false
    @State private var killResult: KillResult?
    @State private var processInfo: ProcessInfo?
    @State private var killHovered = false
    @State private var isDeepResearching = false
    @State private var deepHovered = false

    private enum KillResult { case success, failure }

    private var lang: AILanguage { appState.aiLanguage }
    private var entityKey: String { "port:\(item.process):\(item.port)" }

    private var context: String {
        var lines = [
            "Process: \(item.process)",
            "PID: \(item.pid)",
            "Port: \(item.port)",
            "Address: \(item.address)",
        ]
        if let info = processInfo {
            if !info.fullCommand.isEmpty {
                lines.append("Full command: \(info.fullCommand)")
            }
            if !info.parentChain.isEmpty {
                lines.append("Parent process chain (what launched it):\n\(info.parentChain)")
            }
            if !info.workingDirectory.isEmpty {
                lines.append("Working directory: \(info.workingDirectory)")
            }
            if !info.openFiles.isEmpty {
                lines.append("Key open files:\n\(info.openFiles)")
            }
            if !info.deepResearch.isEmpty {
                lines.append("Deep research data:\n\(info.deepResearch)")
            }
        }
        return lines.joined(separator: "\n")
    }

    private var blocks: [AIAnalysisBlock] {
        [
            AIAnalysisBlock(
                id: "purpose", titleKey: L10n.purpose,
                icon: "info.circle", color: .blue,
                prompt: """
                Based on the full command line, parent process chain, working directory, and open files below, \
                identify SPECIFICALLY what launched this process and what project/app it belongs to. \
                Do NOT give generic explanations about what node/python/etc is. \
                Tell me: which app or tool started it, from which directory, and what it's serving. \
                If there is package.json or project config data, use it to identify the project name and purpose. \
                \(context)
                """
            ),
            AIAnalysisBlock(
                id: "safety", titleKey: L10n.safetyAssessment,
                icon: "shield.checkered", color: .green,
                prompt: """
                Based on the actual command and files below, assess security. \
                Is this a known tool? Is the port exposed externally or only locally? \
                \(context)
                """
            ),
            AIAnalysisBlock(
                id: "impact", titleKey: L10n.impact,
                icon: "bolt.fill", color: .orange,
                prompt: """
                Based on the command and parent process below, what specifically breaks if I kill this? \
                Which app or dev server will stop working? \
                \(context)
                """
            ),
            AIAnalysisBlock(
                id: "advice", titleKey: L10n.advice,
                icon: "lightbulb.fill", color: .purple,
                prompt: """
                Based on the actual process info below, give specific advice. \
                Should I keep it running? Is it a dev tool I started or something unexpected? \
                \(context)
                """
            ),
        ]
    }

    var body: some View {
        ScrollView {
            VStack(spacing: 12) {
                header.bentoBlock()
                infoSection.bentoBlock()

                if monitorService.sessions[entityKey] != nil {
                    MonitorLogView(entityKey: entityKey).bentoBlock()
                }

                if let info = processInfo, info.isEmpty {
                    deepResearchPrompt.bentoBlock()
                }

                AIReportView(entityKey: entityKey, blocks: blocks, manualStart: true).bentoBlock()
            }
            .padding(16)
        }
        .navigationTitle("\(item.process):\(item.port)")
        .task {
            let info = await PortService.inspectProcess(pid: item.pid)
            processInfo = info
            // Trigger AI analysis only after process info is collected
            appState.scheduleAnalysis(entityKey: entityKey, blocks: blocks)
        }
        .alert(L10n.t(L10n.killProcess, lang), isPresented: $showKillConfirm) {
            Button(L10n.t(L10n.killProcess, lang), role: .destructive) {
                Task {
                    let success = await PortService.kill(pid: item.pid)
                    killResult = success ? .success : .failure
                    if success {
                        await appState.loadAll()
                        dismiss()
                    }
                }
            }
        } message: {
            Text(
                L10n.t(L10n.killConfirm, lang)
                    .replacingOccurrences(of: "%@", with: item.process, options: [], range: nil)
                    .replacingOccurrences(of: "%@", with: item.pid)
            )
        }
    }

    private var deepResearchPrompt: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(L10n.t(L10n.deepResearchDesc, lang))
                .font(.system(size: 12))
                .foregroundStyle(.secondary)

            Button {
                guard !isDeepResearching else { return }
                isDeepResearching = true
                Task {
                    let cwd = processInfo?.workingDirectory ?? ""
                    let result = await PortService.deepInspect(pid: item.pid, cwd: cwd)
                    if let existing = processInfo {
                        processInfo = ProcessInfo(
                            fullCommand: existing.fullCommand,
                            parentChain: existing.parentChain,
                            workingDirectory: existing.workingDirectory,
                            openFiles: existing.openFiles,
                            deepResearch: result
                        )
                    }
                    // Clear cached AI results so they re-analyze with new data
                    let prefix = entityKey + ":"
                    for key in appState.aiCache.keys where key.hasPrefix(prefix) {
                        appState.aiCache.removeValue(forKey: key)
                    }
                    isDeepResearching = false
                }
            } label: {
                HStack(spacing: 6) {
                    if isDeepResearching {
                        ProgressView()
                            .controlSize(.small)
                    } else {
                        Image(systemName: "magnifyingglass.circle.fill")
                            .font(.system(size: 12))
                    }
                    Text(isDeepResearching ? L10n.t(L10n.researching, lang) : L10n.t(L10n.deepResearch, lang))
                        .font(.system(size: 12, weight: .medium))
                }
                .foregroundStyle(deepHovered ? .white : .blue)
                .padding(.horizontal, 10)
                .padding(.vertical, 6)
                .background(deepHovered ? Color.blue.opacity(0.6) : Color.blue.opacity(0.12))
                .clipShape(RoundedRectangle(cornerRadius: 8))
            }
            .buttonStyle(.plain)
            .disabled(isDeepResearching)
            .onHover { hovering in
                withAnimation(.easeInOut(duration: 0.15)) { deepHovered = hovering }
                if hovering { NSCursor.pointingHand.push() } else { NSCursor.pop() }
            }
        }
    }

    private var header: some View {
        HStack(spacing: 12) {
            Image(systemName: "network")
                .font(.largeTitle)
                .foregroundStyle(.teal)

            VStack(alignment: .leading, spacing: 2) {
                Text(item.process)
                    .font(.title2.weight(.semibold))
                Text("\(L10n.t(L10n.listeningOnPort, lang)) \(item.port)")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }

            Spacer()

            Button {
                showKillConfirm = true
            } label: {
                HStack(spacing: 5) {
                    Image(systemName: "xmark.circle.fill")
                        .font(.system(size: 11))
                    Text(L10n.t(L10n.killProcess, lang))
                        .font(.system(size: 12, weight: .medium))
                }
                .foregroundStyle(killHovered ? .white : .red)
                .padding(.horizontal, 10)
                .padding(.vertical, 6)
                .background(killHovered ? Color.red.opacity(0.8) : Color.red.opacity(0.12))
                .clipShape(RoundedRectangle(cornerRadius: 8))
            }
            .buttonStyle(.plain)
            .onHover { hovering in
                withAnimation(.easeInOut(duration: 0.15)) { killHovered = hovering }
                if hovering { NSCursor.pointingHand.push() } else { NSCursor.pop() }
            }

            MonitorButton(
                entityKey: entityKey,
                displayName: "\(item.process):\(item.port)",
                capability: item.monitorCapability,
                lang: lang,
                resolvePID: { Int32(item.pid) ?? nil },
                processName: item.process
            )
        }
    }

    private var infoSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(L10n.t(L10n.details, lang))
                .font(.headline)

            FlowLayout(spacing: 8) {
                InfoBlock(title: L10n.t(L10n.process, lang), value: item.process)
                InfoBlock(title: "PID", value: item.pid, mono: true)
                InfoBlock(title: L10n.t(L10n.port, lang), value: item.port, mono: true)
                InfoBlock(title: L10n.t(L10n.address, lang), value: item.address, color: .secondary, mono: true)

                if let date = item.processStartDate {
                    InfoBlock(
                        title: L10n.t(L10n.dateStarted, lang),
                        value: date.formatted(date: .abbreviated, time: .shortened)
                    )
                }
            }

            if let info = processInfo {
                if !info.fullCommand.isEmpty {
                    InfoBlock(title: "Command", value: info.fullCommand, mono: true)
                }
                if !info.parentChain.isEmpty {
                    InfoBlock(title: "Parent", value: info.parentChain, mono: true)
                }
                if !info.workingDirectory.isEmpty {
                    InfoBlock(title: "CWD", value: info.workingDirectory, mono: true)
                }
            }
        }
    }
}
