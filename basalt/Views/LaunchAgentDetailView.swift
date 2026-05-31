import SwiftUI
import AppKit

struct LaunchAgentDetailView: View {
    let item: LaunchItem
    @Environment(AppState.self) private var appState
    @Environment(MonitorService.self) private var monitorService
    @Environment(\.dismiss) private var dismiss
    @State private var showActionConfirm = false
    @State private var actionHovered = false

    private var lang: AILanguage { appState.aiLanguage }
    private var entityKey: String { "launch:\(item.label)" }

    private var context: String {
        """
        Label: \(item.label)
        Path: \(item.path)
        Category: \(item.category.rawValue)
        Program: \(item.programPath ?? "N/A")
        Arguments: \(item.programArguments?.joined(separator: " ") ?? "N/A")
        RunAtLoad: \(item.runAtLoad)
        KeepAlive: \(item.keepAlive)
        Running: \(item.isRunning)
        """
    }

    private var blocks: [AIAnalysisBlock] {
        [
            AIAnalysisBlock(
                id: "purpose", titleKey: L10n.purpose,
                icon: "info.circle", color: .blue,
                prompt: "What does this macOS launch agent do? \(context)"
            ),
            AIAnalysisBlock(
                id: "safety", titleKey: L10n.safetyAssessment,
                icon: "shield.checkered", color: .green,
                prompt: "Is this macOS launch agent safe? Any security concerns? \(context)"
            ),
            AIAnalysisBlock(
                id: "impact", titleKey: L10n.impact,
                icon: "bolt.fill", color: .orange,
                prompt: "What happens if this launch agent is disabled or removed? \(context)"
            ),
            AIAnalysisBlock(
                id: "advice", titleKey: L10n.advice,
                icon: "lightbulb.fill", color: .purple,
                prompt: "Should the user keep, disable, or remove this launch agent? \(context)"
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
                AIReportView(entityKey: entityKey, blocks: blocks).bentoBlock()
            }
            .padding(16)
        }
        .navigationTitle(item.shortName)
        .alert(
            item.isRunning ? L10n.t(L10n.disable, lang) : L10n.t(L10n.enable, lang),
            isPresented: $showActionConfirm
        ) {
            Button(item.isRunning ? L10n.t(L10n.disable, lang) : L10n.t(L10n.enable, lang), role: .destructive) {
                Task {
                    let success: Bool
                    if item.isRunning {
                        success = await LaunchAgentService.disable(path: item.path)
                    } else {
                        success = await LaunchAgentService.enable(path: item.path)
                    }
                    if success {
                        await appState.loadAll()
                        dismiss()
                    }
                }
            }
        } message: {
            Text(
                (item.isRunning
                    ? L10n.t(L10n.disableConfirm, lang)
                    : L10n.t(L10n.enableConfirm, lang)
                ).replacingOccurrences(of: "%@", with: item.label)
            )
        }
    }

    private var header: some View {
        HStack(spacing: 12) {
            Circle()
                .fill(item.isRunning ? .green : .gray.opacity(0.4))
                .frame(width: 12, height: 12)

            VStack(alignment: .leading, spacing: 2) {
                Text(item.label)
                    .font(.title2.weight(.semibold))
                Text(item.vendor)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }

            Spacer()

            Button {
                showActionConfirm = true
            } label: {
                HStack(spacing: 5) {
                    Image(systemName: item.isRunning ? "pause.circle.fill" : "play.circle.fill")
                        .font(.system(size: 11))
                    Text(item.isRunning ? L10n.t(L10n.disable, lang) : L10n.t(L10n.enable, lang))
                        .font(.system(size: 12, weight: .medium))
                }
                .foregroundStyle(actionHovered ? .white : (item.isRunning ? .orange : .green))
                .padding(.horizontal, 10)
                .padding(.vertical, 6)
                .background(actionHovered
                    ? (item.isRunning ? Color.orange.opacity(0.8) : Color.green.opacity(0.8))
                    : (item.isRunning ? Color.orange.opacity(0.12) : Color.green.opacity(0.12)))
                .clipShape(RoundedRectangle(cornerRadius: 8))
            }
            .buttonStyle(.plain)
            .onHover { hovering in
                withAnimation(.easeInOut(duration: 0.15)) { actionHovered = hovering }
                if hovering { NSCursor.pointingHand.push() } else { NSCursor.pop() }
            }

            MonitorButton(
                entityKey: entityKey,
                displayName: item.shortName,
                capability: item.monitorCapability,
                lang: lang,
                resolvePID: { await monitorService.resolvePID(for: item) },
                processName: item.summary
            )

            HStack(spacing: 6) {
                categoryBadge
                if item.runAtLoad {
                    badge(L10n.t(L10n.autoStart, lang), color: .blue)
                }
                if item.keepAlive {
                    badge(L10n.t(L10n.persistent, lang), color: .orange)
                }
                if item.isRunning {
                    badge(L10n.t(L10n.running, lang), color: .green)
                } else {
                    badge(L10n.t(L10n.stopped, lang), color: .secondary)
                }
            }
        }
    }

    private var infoSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(L10n.t(L10n.details, lang))
                .font(.headline)

            FlowLayout(spacing: 8) {
                InfoBlock(title: L10n.t(L10n.label, lang), value: item.label, mono: true)
                InfoBlock(title: L10n.t(L10n.path, lang), value: item.path, color: .secondary, mono: true)
                InfoBlock(title: L10n.t(L10n.category, lang), value: localizedCategory)

                if let prog = item.programPath {
                    InfoBlock(title: L10n.t(L10n.program, lang), value: prog, mono: true)
                }
                if let args = item.programArguments, !args.isEmpty {
                    InfoBlock(title: L10n.t(L10n.arguments, lang), value: args.joined(separator: " "), color: .secondary, mono: true)
                }

                BoolBlock(
                    title: L10n.t(L10n.runAtLoad, lang),
                    value: item.runAtLoad,
                    yesText: L10n.t(L10n.yes, lang),
                    noText: L10n.t(L10n.no, lang)
                )
                BoolBlock(
                    title: "Keep Alive",
                    value: item.keepAlive,
                    yesText: L10n.t(L10n.yes, lang),
                    noText: L10n.t(L10n.no, lang),
                    activeColor: .orange
                )
                StatusBlock(
                    title: L10n.t(L10n.status, lang),
                    isActive: item.isRunning,
                    activeText: L10n.t(L10n.running, lang),
                    inactiveText: L10n.t(L10n.notRunning, lang)
                )

                if let date = item.fileDate {
                    InfoBlock(
                        title: L10n.t(L10n.dateModified, lang),
                        value: date.formatted(date: .abbreviated, time: .shortened)
                    )
                }
            }
        }
    }

    private var localizedCategory: String {
        switch item.category {
        case .custom: L10n.t(L10n.customUser, lang)
        case .thirdParty: L10n.t(L10n.thirdParty, lang)
        case .appleSystem: L10n.t(L10n.appleSystem, lang)
        }
    }

    private var categoryBadge: some View {
        let color: Color = switch item.category {
        case .custom: .blue
        case .thirdParty: .orange
        case .appleSystem: .secondary
        }
        return badge(localizedCategory, color: color)
    }

    private func badge(_ text: String, color: Color) -> some View {
        Text(text)
            .font(.system(size: 11, weight: .medium))
            .padding(.horizontal, 8)
            .padding(.vertical, 4)
            .background(color.opacity(0.12))
            .foregroundStyle(color)
            .clipShape(RoundedRectangle(cornerRadius: 6))
    }
}
