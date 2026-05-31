import SwiftUI

struct PortsView: View {
    @Environment(AppState.self) private var appState
    @Environment(MonitorService.self) private var monitorService
    @State private var searchText = ""
    @State private var isSelectMode = false
    @State private var selectedIDs: Set<UUID> = []
    @State private var showBulkConfirm = false
    @State private var showContextConfirm = false
    @State private var contextItem: ListeningPort?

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
                filterBar

                if isSelectMode && !selectedIDs.isEmpty {
                    selectionBar
                }

                LazyVGrid(columns: columns, spacing: 12) {
                    ForEach(filtered) { item in
                        if isSelectMode {
                            Button {
                                if selectedIDs.contains(item.id) {
                                    selectedIDs.remove(item.id)
                                } else {
                                    selectedIDs.insert(item.id)
                                }
                            } label: {
                                PortCard(
                                    item: item,
                                    lang: lang,
                                    isAnalyzed: appState.isAnalyzed("port:\(item.process):\(item.port)"),
                                    isMonitoring: monitorService.isMonitoring("port:\(item.process):\(item.port)")
                                )
                                .overlay(alignment: .topLeading) {
                                    Image(systemName: selectedIDs.contains(item.id) ? "checkmark.circle.fill" : "circle")
                                        .font(.system(size: 16))
                                        .foregroundStyle(selectedIDs.contains(item.id) ? .blue : .secondary)
                                        .padding(8)
                                }
                            }
                            .buttonStyle(.plain)
                        } else {
                            NavigationLink(value: item) {
                                PortCard(
                                    item: item,
                                    lang: lang,
                                    isAnalyzed: appState.isAnalyzed("port:\(item.process):\(item.port)"),
                                    isMonitoring: monitorService.isMonitoring("port:\(item.process):\(item.port)")
                                )
                            }
                            .buttonStyle(.plain)
                            .contextMenu {
                                Button(role: .destructive) {
                                    contextItem = item
                                    showContextConfirm = true
                                } label: {
                                    Label(L10n.t(L10n.killProcess, lang), systemImage: "xmark.circle")
                                }
                            }
                        }
                    }
                }
            }
            .padding(12)
        }
        .navigationDestination(for: ListeningPort.self) { item in
            PortDetailView(item: item)
        }
        .alert(L10n.t(L10n.killProcess, lang), isPresented: $showContextConfirm) {
            if let target = contextItem {
                Button(L10n.t(L10n.killProcess, lang), role: .destructive) {
                    Task {
                        _ = await PortService.kill(pid: target.pid)
                        await appState.loadAll()
                    }
                }
            }
        } message: {
            if let target = contextItem {
                Text(
                    L10n.t(L10n.killConfirm, lang)
                        .replacingOccurrences(of: "%@", with: target.process, options: [], range: nil)
                        .replacingOccurrences(of: "%@", with: target.pid)
                )
            }
        }
        .alert(L10n.t(L10n.bulkConfirm, lang).replacingOccurrences(of: "%@", with: "\(selectedIDs.count)"), isPresented: $showBulkConfirm) {
            Button(L10n.t(L10n.killSelected, lang).replacingOccurrences(of: "%@", with: "\(selectedIDs.count)"), role: .destructive) {
                Task {
                    let items = appState.ports.filter { selectedIDs.contains($0.id) }
                    for item in items {
                        _ = await PortService.kill(pid: item.pid)
                    }
                    await appState.loadAll()
                    selectedIDs.removeAll()
                    isSelectMode = false
                }
            }
        }
    }

    private var filterBar: some View {
        HStack(spacing: 8) {
            selectButton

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
    }

    private var selectButton: some View {
        let borderColor: Color = isSelectMode ? .blue.opacity(0.4) : .white.opacity(0.08)
        let bgColor: Color = isSelectMode ? .blue.opacity(0.15) : .white.opacity(0.03)

        return Button {
            isSelectMode.toggle()
            if !isSelectMode { selectedIDs.removeAll() }
        } label: {
            Text(L10n.t(L10n.selectMode, lang))
                .font(.system(size: 12, weight: isSelectMode ? .semibold : .regular))
                .foregroundStyle(isSelectMode ? .blue : .primary)
                .padding(.horizontal, 12)
                .padding(.vertical, 8)
                .background(
                    RoundedRectangle(cornerRadius: 10)
                        .fill(bgColor)
                )
                .overlay(
                    RoundedRectangle(cornerRadius: 10)
                        .strokeBorder(borderColor, lineWidth: 1)
                )
        }
        .buttonStyle(.plain)
    }

    private var selectionBar: some View {
        HStack(spacing: 12) {
            Text("\(selectedIDs.count) selected")
                .font(.system(size: 12, weight: .medium))

            Spacer()

            Button {
                selectedIDs.removeAll()
            } label: {
                Text(L10n.t(L10n.deselectAll, lang))
                    .font(.system(size: 12))
                    .foregroundStyle(.secondary)
            }
            .buttonStyle(.plain)

            Button {
                showBulkConfirm = true
            } label: {
                Text(L10n.t(L10n.killSelected, lang).replacingOccurrences(of: "%@", with: "\(selectedIDs.count)"))
                    .font(.system(size: 12, weight: .medium))
                    .foregroundStyle(.white)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 6)
                    .background(Color.red.opacity(0.8))
                    .clipShape(RoundedRectangle(cornerRadius: 8))
            }
            .buttonStyle(.plain)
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
}

private struct PortCard: View {
    let item: ListeningPort
    let lang: AILanguage
    let isAnalyzed: Bool
    var isMonitoring: Bool = false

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

                if let date = item.processStartDate {
                    Text(date.formatted(date: .abbreviated, time: .shortened))
                        .font(.system(size: 10))
                        .foregroundStyle(.tertiary)
                }

                HStack(spacing: 4) {
                    TagView(text: "LISTEN", color: .teal)
                    TagView(text: "PID \(item.pid)", color: .secondary)
                }
            }
        }
        .cardStyle(isAnalyzed: isAnalyzed, isMonitoring: isMonitoring)
    }
}
