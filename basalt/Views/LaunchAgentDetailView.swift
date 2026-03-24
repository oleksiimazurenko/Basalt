import SwiftUI

struct LaunchAgentDetailView: View {
    let item: LaunchItem
    @Environment(AppState.self) private var appState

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
                AIReportView(entityKey: entityKey, blocks: blocks).bentoBlock()
            }
            .padding(16)
        }
        .navigationTitle(item.shortName)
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
