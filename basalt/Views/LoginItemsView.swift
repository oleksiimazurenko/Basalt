import SwiftUI

struct LoginItemsView: View {
    @Environment(AppState.self) private var appState
    @Environment(MonitorService.self) private var monitorService
    @State private var searchText = ""

    private var lang: AILanguage { appState.aiLanguage }
    private let columns = Array(repeating: GridItem(.flexible(), spacing: 12), count: 4)

    private var filtered: [LoginItem] {
        guard !searchText.isEmpty else { return appState.loginItems }
        return appState.loginItems.filter {
            $0.name.localizedCaseInsensitiveContains(searchText)
                || $0.path.localizedCaseInsensitiveContains(searchText)
        }
    }

    var body: some View {
        Group {
            if filtered.isEmpty {
                ContentUnavailableView(
                    L10n.t(L10n.loginItems, lang),
                    systemImage: "person.badge.key",
                    description: Text(L10n.t(L10n.noCronJobsDesc, lang))
                )
            } else {
                ScrollView {
                    VStack(spacing: 12) {
                        HStack(spacing: 8) {
                            Text(L10n.t(L10n.appsAtLogin, lang))
                                .font(.system(size: 12))
                                .foregroundStyle(.secondary)
                                .padding(.horizontal, 12)
                                .padding(.vertical, 8)
                                .background(Color.white.opacity(0.03))
                                .clipShape(RoundedRectangle(cornerRadius: 10))
                                .overlay(
                                    RoundedRectangle(cornerRadius: 10)
                                        .strokeBorder(Color.white.opacity(0.08), lineWidth: 1)
                                )

                            HStack(spacing: 8) {
                                Image(systemName: "magnifyingglass")
                                    .foregroundStyle(.secondary)
                                    .font(.system(size: 12))
                                TextField(L10n.t(L10n.search, lang), text: $searchText)
                                    .textFieldStyle(.plain)
                                    .font(.system(size: 13))

                                Text("\(filtered.count)")
                                    .font(.system(size: 11, weight: .medium))
                                    .foregroundStyle(.secondary)
                                    .monospacedDigit()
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

                        LazyVGrid(columns: columns, spacing: 12) {
                            ForEach(filtered) { item in
                                NavigationLink(value: item) {
                                    LoginItemCard(
                                        item: item,
                                        lang: lang,
                                        isAnalyzed: appState.isAnalyzed("login:\(item.name)"),
                                        isMonitoring: monitorService.isMonitoring("login:\(item.name)")
                                    )
                                }
                                .buttonStyle(.plain)
                            }
                        }
                    }
                    .padding(12)
                }
            }
        }
        .navigationDestination(for: LoginItem.self) { item in
            LoginItemDetailView(item: item)
        }
    }
}

private struct LoginItemCard: View {
    let item: LoginItem
    let lang: AILanguage
    let isAnalyzed: Bool
    var isMonitoring: Bool = false

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(item.name)
                .font(.system(size: 13, weight: .semibold))
                .lineLimit(1)

            Spacer(minLength: 0)

            VStack(alignment: .leading, spacing: 6) {
                Text(item.path)
                    .font(.system(size: 11))
                    .foregroundStyle(.secondary)
                    .lineLimit(1)

                if let date = item.installedDate {
                    Text(date.formatted(date: .abbreviated, time: .omitted))
                        .font(.system(size: 10))
                        .foregroundStyle(.tertiary)
                }

                HStack(spacing: 4) {
                    TagView(text: "Login", color: .green)
                    if item.hidden {
                        TagView(text: L10n.t(L10n.hidden, lang), color: .orange)
                    }
                }
            }
        }
        .cardStyle(isAnalyzed: isAnalyzed, isMonitoring: isMonitoring)
    }
}
