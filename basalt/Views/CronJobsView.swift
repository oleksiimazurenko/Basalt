import SwiftUI

struct CronJobsView: View {
    @Environment(AppState.self) private var appState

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
                    LazyVGrid(columns: columns, spacing: 12) {
                        ForEach(appState.cronJobs) { item in
                            NavigationLink(value: item) {
                                CronJobCard(
                                    item: item,
                                    lang: lang,
                                    isAnalyzed: appState.isAnalyzed("cron:\(item.rawLine)")
                                )
                            }
                            .buttonStyle(.plain)
                        }
                    }
                    .padding(12)
                }
            }
        }
        .navigationDestination(for: CronJob.self) { item in
            CronJobDetailView(item: item)
        }
    }
}

private struct CronJobCard: View {
    let item: CronJob
    let lang: AILanguage
    let isAnalyzed: Bool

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

                TagView(text: L10n.t(L10n.cronJob, lang), color: .cyan)
            }
        }
        .cardStyle(isAnalyzed: isAnalyzed)
    }
}
