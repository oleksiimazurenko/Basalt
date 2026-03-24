import SwiftUI

struct CronJobDetailView: View {
    let item: CronJob
    @Environment(AppState.self) private var appState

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
                AIReportView(entityKey: entityKey, blocks: blocks).bentoBlock()
            }
            .padding(16)
        }
        .navigationTitle(item.command)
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
        }
    }

    private var infoSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(L10n.t(L10n.details, lang))
                .font(.headline)

            FlowLayout(spacing: 8) {
                InfoBlock(title: L10n.t(L10n.schedule, lang), value: item.schedule, mono: true)
                InfoBlock(title: L10n.t(L10n.command, lang), value: item.command, mono: true)
            }
        }
    }
}
