import SwiftUI

struct BrewView: View {
    @Environment(AppState.self) private var appState
    @Environment(MonitorService.self) private var monitorService
    @State private var searchText = ""
    @State private var showCasksOnly = false

    private var lang: AILanguage { appState.aiLanguage }
    private let columns = Array(repeating: GridItem(.flexible(), spacing: 12), count: 4)

    private var filtered: [BrewPackage] {
        appState.brewPackages.filter { pkg in
            let matchesType = !showCasksOnly || pkg.isCask
            let matchesSearch = searchText.isEmpty
                || pkg.name.localizedCaseInsensitiveContains(searchText)
            return matchesType && matchesSearch
        }
    }

    var body: some View {
        ScrollView {
            VStack(spacing: 12) {
                HStack(spacing: 8) {
                    Toggle(L10n.t(L10n.casksOnly, lang), isOn: $showCasksOnly)
                        .toggleStyle(.switch)
                        .controlSize(.mini)
                        .font(.system(size: 12))
                        .padding(.horizontal, 12)
                        .padding(.vertical, 8)
                        .frame(maxHeight: .infinity)
                        .background(Color.white.opacity(0.03))
                        .clipShape(RoundedRectangle(cornerRadius: 10))
                        .overlay(
                            RoundedRectangle(cornerRadius: 10)
                                .strokeBorder(Color.white.opacity(0.08), lineWidth: 1)
                        )
                        .fixedSize(horizontal: true, vertical: false)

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
                    .frame(maxHeight: .infinity)
                    .background(Color.white.opacity(0.03))
                    .clipShape(RoundedRectangle(cornerRadius: 10))
                    .overlay(
                        RoundedRectangle(cornerRadius: 10)
                            .strokeBorder(Color.white.opacity(0.08), lineWidth: 1)
                    )
                }
                .fixedSize(horizontal: false, vertical: true)

                LazyVGrid(columns: columns, spacing: 12) {
                    ForEach(filtered) { pkg in
                        NavigationLink(value: pkg) {
                            BrewCard(
                                item: pkg,
                                lang: lang,
                                isAnalyzed: appState.isAnalyzed("brew:\(pkg.name)"),
                                isMonitoring: monitorService.isMonitoring("brew:\(pkg.name)")
                            )
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
            .padding(12)
        }
        .navigationDestination(for: BrewPackage.self) { item in
            BrewDetailView(item: item)
        }
    }
}

private struct BrewCard: View {
    let item: BrewPackage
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
                Text(item.version)
                    .font(.system(size: 11))
                    .foregroundStyle(.secondary)
                    .lineLimit(1)

                if let date = item.installedDate {
                    Text(date.formatted(date: .abbreviated, time: .omitted))
                        .font(.system(size: 10))
                        .foregroundStyle(.tertiary)
                }

                TagView(
                    text: item.isCask ? L10n.t(L10n.cask, lang) : L10n.t(L10n.formula, lang),
                    color: item.isCask ? .purple : .secondary
                )
            }
        }
        .cardStyle(isAnalyzed: isAnalyzed, isMonitoring: isMonitoring)
    }
}
