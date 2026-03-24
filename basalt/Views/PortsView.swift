import SwiftUI

struct PortsView: View {
    @Environment(AppState.self) private var appState
    @State private var searchText = ""

    private var lang: AILanguage { appState.aiLanguage }
    private let columns = Array(repeating: GridItem(.flexible(), spacing: 12), count: 4)

    private var filtered: [ListeningPort] {
        guard !searchText.isEmpty else { return appState.ports }
        return appState.ports.filter {
            $0.process.localizedCaseInsensitiveContains(searchText)
                || $0.port.contains(searchText)
                || $0.pid.contains(searchText)
        }
    }

    var body: some View {
        ScrollView {
            VStack(spacing: 12) {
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

                LazyVGrid(columns: columns, spacing: 12) {
                    ForEach(filtered) { item in
                        NavigationLink(value: item) {
                            PortCard(
                                item: item,
                                lang: lang,
                                isAnalyzed: appState.isAnalyzed("port:\(item.process):\(item.port)")
                            )
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
            .padding(12)
        }
        .navigationDestination(for: ListeningPort.self) { item in
            PortDetailView(item: item)
        }
    }
}

private struct PortCard: View {
    let item: ListeningPort
    let lang: AILanguage
    let isAnalyzed: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(item.process)
                .font(.system(size: 13, weight: .semibold))
                .lineLimit(1)

            Spacer(minLength: 0)

            VStack(alignment: .leading, spacing: 6) {
                Text(":\(item.port)")
                    .font(.system(size: 18, weight: .bold, design: .monospaced))
                    .foregroundStyle(.secondary)

                HStack(spacing: 4) {
                    TagView(text: "LISTEN", color: .teal)
                    TagView(text: "PID \(item.pid)", color: .secondary)
                }
            }
        }
        .cardStyle(isAnalyzed: isAnalyzed)
    }
}
