import SwiftUI
import AppKit

struct CronJobDetailView: View {
    let item: CronJob
    @Environment(AppState.self) private var appState
    @Environment(MonitorService.self) private var monitorService
    @Environment(\.dismiss) private var dismiss
    @State private var showRemoveConfirm = false
    @State private var removeHovered = false

    private var lang: AILanguage { appState.aiLanguage }
    private var entityKey: String { "cron:\(item.rawLine)" }

    private var context: String {
        """
        Schedule: \(item.schedule)
        Command: \(item.command)
        Raw: \(item.rawLine)
        """
    }

    private var blocks: [AIAnalysisBlock] {
        [
            AIAnalysisBlock(
                id: "purpose", titleKey: L10n.purpose,
                icon: "info.circle", color: .blue,
                prompt: "What does this cron job do and when does it run (explain schedule in human terms)? \(context)"
            ),
            AIAnalysisBlock(
                id: "safety", titleKey: L10n.safetyAssessment,
                icon: "shield.checkered", color: .green,
                prompt: "Is this cron job safe? Any security concerns? \(context)"
            ),
            AIAnalysisBlock(
                id: "impact", titleKey: L10n.impact,
                icon: "bolt.fill", color: .orange,
                prompt: "What happens if this cron job is removed? \(context)"
            ),
            AIAnalysisBlock(
                id: "advice", titleKey: L10n.advice,
                icon: "lightbulb.fill", color: .purple,
                prompt: "Should the user keep or remove this cron job? \(context)"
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
        .navigationTitle(item.command)
        .alert(L10n.t(L10n.removeCron, lang), isPresented: $showRemoveConfirm) {
            Button(L10n.t(L10n.removeCron, lang), role: .destructive) {
                Task {
                    let success = await CronService.remove(rawLine: item.rawLine)
                    if success {
                        await appState.loadAll()
                        dismiss()
                    }
                }
            }
        } message: {
            Text(
                L10n.t(L10n.removeCronConfirm, lang)
                    .replacingOccurrences(of: "%@", with: item.rawLine)
            )
        }
    }

    private var header: some View {
        HStack(spacing: 12) {
            Image(systemName: "clock.fill")
                .font(.largeTitle)
                .foregroundStyle(.cyan)

            VStack(alignment: .leading, spacing: 2) {
                Text(item.command)
                    .font(.title2.weight(.semibold))
                    .lineLimit(2)
                Text("\(L10n.t(L10n.cronJob, lang)) · \(item.schedule)")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }

            Spacer()

            Button {
                showRemoveConfirm = true
            } label: {
                HStack(spacing: 5) {
                    Image(systemName: "trash.fill")
                        .font(.system(size: 11))
                    Text(L10n.t(L10n.removeCron, lang))
                        .font(.system(size: 12, weight: .medium))
                }
                .foregroundStyle(removeHovered ? .white : .red)
                .padding(.horizontal, 10)
                .padding(.vertical, 6)
                .background(removeHovered ? Color.red.opacity(0.8) : Color.red.opacity(0.12))
                .clipShape(RoundedRectangle(cornerRadius: 8))
            }
            .buttonStyle(.plain)
            .onHover { hovering in
                withAnimation(.easeInOut(duration: 0.15)) { removeHovered = hovering }
                if hovering { NSCursor.pointingHand.push() } else { NSCursor.pop() }
            }

            MonitorButton(
                entityKey: entityKey,
                displayName: item.command,
                capability: item.monitorCapability,
                lang: lang,
                cronCommand: item.command
            )
        }
    }

    private var infoSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(L10n.t(L10n.details, lang))
                .font(.headline)

            FlowLayout(spacing: 8) {
                InfoBlock(title: L10n.t(L10n.schedule, lang), value: item.schedule, mono: true)
                InfoBlock(title: L10n.t(L10n.command, lang), value: item.command, mono: true)

                if let date = item.crontabModified {
                    InfoBlock(
                        title: L10n.t(L10n.dateLastEdited, lang),
                        value: date.formatted(date: .abbreviated, time: .shortened)
                    )
                }
            }
        }
    }
}
