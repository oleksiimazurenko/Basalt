import SwiftUI

struct BrewDetailView: View {
    let item: BrewPackage
    @Environment(AppState.self) private var appState

    private var lang: AILanguage { appState.aiLanguage }
    private var entityKey: String { "brew:\(item.name)" }

    private var context: String {
        """
        Name: \(item.name)
        Version: \(item.version)
        Type: \(item.isCask ? "Cask (GUI app)" : "Formula (CLI tool)")
        """
    }

    private var blocks: [AIAnalysisBlock] {
        [
            AIAnalysisBlock(
                id: "purpose", titleKey: L10n.purpose,
                icon: "info.circle", color: .blue,
                prompt: "What does this Homebrew package do and what are common use cases? \(context)"
            ),
            AIAnalysisBlock(
                id: "safety", titleKey: L10n.safetyAssessment,
                icon: "shield.checkered", color: .green,
                prompt: "Is this Homebrew package safe? Any security concerns? \(context)"
            ),
            AIAnalysisBlock(
                id: "impact", titleKey: L10n.impact,
                icon: "bolt.fill", color: .orange,
                prompt: "What happens if this package is uninstalled? What depends on it? \(context)"
            ),
            AIAnalysisBlock(
                id: "advice", titleKey: L10n.advice,
                icon: "lightbulb.fill", color: .purple,
                prompt: "Should the user keep this package installed? Any recommendations? \(context)"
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
        .navigationTitle(item.name)
    }

    private var header: some View {
        HStack(spacing: 12) {
            Image(systemName: item.isCask ? "macwindow" : "terminal")
                .font(.largeTitle)
                .foregroundStyle(item.isCask ? .purple : .primary)

            VStack(alignment: .leading, spacing: 2) {
                Text(item.name)
                    .font(.title2.weight(.semibold))
                Text(item.version)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }

            Spacer()

            TagView(
                text: item.isCask ? L10n.t(L10n.cask, lang) : L10n.t(L10n.formula, lang),
                color: item.isCask ? .purple : .primary
            )
        }
    }

    private var infoSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(L10n.t(L10n.details, lang))
                .font(.headline)

            FlowLayout(spacing: 8) {
                InfoBlock(title: L10n.t(L10n.name, lang), value: item.name)
                InfoBlock(title: L10n.t(L10n.version, lang), value: item.version, mono: true)
                InfoBlock(
                    title: L10n.t(L10n.type, lang),
                    value: item.isCask ? L10n.t(L10n.caskDesc, lang) : L10n.t(L10n.formulaDesc, lang)
                )
            }
        }
    }
}
