import SwiftUI

struct LoginItemDetailView: View {
    let item: LoginItem
    @Environment(AppState.self) private var appState
    @Environment(MonitorService.self) private var monitorService

    private var lang: AILanguage { appState.aiLanguage }
    private var entityKey: String { "login:\(item.name)" }

    private var context: String {
        """
        Name: \(item.name)
        Path: \(item.path)
        Hidden: \(item.hidden)
        """
    }

    private var blocks: [AIAnalysisBlock] {
        [
            AIAnalysisBlock(
                id: "purpose", titleKey: L10n.purpose,
                icon: "info.circle", color: .blue,
                prompt: "What does this macOS login item do? \(context)"
            ),
            AIAnalysisBlock(
                id: "safety", titleKey: L10n.safetyAssessment,
                icon: "shield.checkered", color: .green,
                prompt: "Is this login item safe? Any security concerns? \(context)"
            ),
            AIAnalysisBlock(
                id: "impact", titleKey: L10n.impact,
                icon: "bolt.fill", color: .orange,
                prompt: "What happens if this login item is removed from startup? \(context)"
            ),
            AIAnalysisBlock(
                id: "advice", titleKey: L10n.advice,
                icon: "lightbulb.fill", color: .purple,
                prompt: "Should the user keep this as a login item or remove it? \(context)"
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
        .navigationTitle(item.name)
    }

    private var header: some View {
        HStack(spacing: 12) {
            Image(systemName: "app.fill")
                .font(.largeTitle)
                .foregroundStyle(.blue)

            VStack(alignment: .leading, spacing: 2) {
                Text(item.name)
                    .font(.title2.weight(.semibold))
                Text(L10n.t(L10n.loginItem, lang))
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }

            Spacer()

            MonitorButton(
                entityKey: entityKey,
                displayName: item.name,
                capability: item.monitorCapability,
                lang: lang,
                resolvePID: { await monitorService.resolvePID(for: item) },
                processName: item.name
            )

            HStack(spacing: 6) {
                TagView(text: "Login", color: .green)
                if item.hidden {
                    TagView(text: L10n.t(L10n.hidden, lang), color: .orange)
                }
            }
        }
    }

    private var infoSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(L10n.t(L10n.details, lang))
                .font(.headline)

            FlowLayout(spacing: 8) {
                InfoBlock(title: L10n.t(L10n.name, lang), value: item.name)
                InfoBlock(title: L10n.t(L10n.path, lang), value: item.path, color: .secondary, mono: true)
                BoolBlock(
                    title: L10n.t(L10n.hidden, lang),
                    value: item.hidden,
                    yesText: "\(L10n.t(L10n.yes, lang)) — \(L10n.t(L10n.hiddenDesc, lang))",
                    noText: L10n.t(L10n.no, lang),
                    activeColor: .orange
                )

                if let date = item.installedDate {
                    InfoBlock(
                        title: L10n.t(L10n.dateInstalled, lang),
                        value: date.formatted(date: .abbreviated, time: .shortened)
                    )
                }
            }
        }
    }
}
