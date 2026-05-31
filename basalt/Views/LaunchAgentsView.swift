import SwiftUI

struct LaunchAgentsView: View {
    @Environment(AppState.self) private var appState
    @Environment(MonitorService.self) private var monitorService
    @State private var selectedCategory: LaunchItemCategory?
    @State private var searchText = ""
    @State private var isSelectMode = false
    @State private var selectedIDs: Set<UUID> = []
    @State private var showBulkConfirm = false
    @State private var showContextConfirm = false
    @State private var contextItem: LaunchItem?

    private var lang: AILanguage { appState.aiLanguage }
    private let columns = Array(repeating: GridItem(.flexible(), spacing: 12), count: 4)

    private var filtered: [LaunchItem] {
        appState.launchItems.filter { item in
            let matchesCategory = selectedCategory == nil || item.category == selectedCategory
            let matchesSearch = searchText.isEmpty
                || item.label.localizedCaseInsensitiveContains(searchText)
                || item.summary.localizedCaseInsensitiveContains(searchText)
            return matchesCategory && matchesSearch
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
                                LaunchAgentCard(
                                    item: item,
                                    lang: lang,
                                    isAnalyzed: appState.isAnalyzed("launch:\(item.label)"),
                                    isMonitoring: monitorService.isMonitoring("launch:\(item.label)")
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
                                LaunchAgentCard(
                                    item: item,
                                    lang: lang,
                                    isAnalyzed: appState.isAnalyzed("launch:\(item.label)"),
                                    isMonitoring: monitorService.isMonitoring("launch:\(item.label)")
                                )
                            }
                            .buttonStyle(.plain)
                            .contextMenu {
                                Button {
                                    contextItem = item
                                    showContextConfirm = true
                                } label: {
                                    Label(
                                        item.isRunning ? L10n.t(L10n.disable, lang) : L10n.t(L10n.enable, lang),
                                        systemImage: item.isRunning ? "pause.circle" : "play.circle"
                                    )
                                }
                            }
                        }
                    }
                }
            }
            .padding(12)
        }
        .navigationDestination(for: LaunchItem.self) { item in
            LaunchAgentDetailView(item: item)
        }
        .alert(
            contextItem.map { $0.isRunning ? L10n.t(L10n.disable, lang) : L10n.t(L10n.enable, lang) } ?? "",
            isPresented: $showContextConfirm
        ) {
            if let target = contextItem {
                Button(target.isRunning ? L10n.t(L10n.disable, lang) : L10n.t(L10n.enable, lang), role: .destructive) {
                    Task {
                        if target.isRunning {
                            _ = await LaunchAgentService.disable(path: target.path)
                        } else {
                            _ = await LaunchAgentService.enable(path: target.path)
                        }
                        await appState.loadAll()
                    }
                }
            }
        } message: {
            if let target = contextItem {
                Text(
                    (target.isRunning
                        ? L10n.t(L10n.disableConfirm, lang)
                        : L10n.t(L10n.enableConfirm, lang)
                    ).replacingOccurrences(of: "%@", with: target.label)
                )
            }
        }
        .alert(L10n.t(L10n.bulkConfirm, lang).replacingOccurrences(of: "%@", with: "\(selectedIDs.count)"), isPresented: $showBulkConfirm) {
            Button(L10n.t(L10n.disableSelected, lang).replacingOccurrences(of: "%@", with: "\(selectedIDs.count)"), role: .destructive) {
                Task {
                    let items = appState.launchItems.filter { selectedIDs.contains($0.id) }
                    for item in items {
                        if item.isRunning {
                            _ = await LaunchAgentService.disable(path: item.path)
                        }
                    }
                    await appState.loadAll()
                    selectedIDs.removeAll()
                    isSelectMode = false
                }
            }
        }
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
                Text(L10n.t(L10n.disableSelected, lang).replacingOccurrences(of: "%@", with: "\(selectedIDs.count)"))
                    .font(.system(size: 12, weight: .medium))
                    .foregroundStyle(.white)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 6)
                    .background(Color.orange.opacity(0.8))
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

    private var filterBar: some View {
        HStack(spacing: 8) {
            categoryButton(nil, label: L10n.t(L10n.all, lang))
            ForEach(LaunchItemCategory.allCases) { cat in
                categoryButton(cat, label: localizedCategory(cat))
            }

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

    private func categoryButton(_ cat: LaunchItemCategory?, label: String) -> some View {
        let isSelected = selectedCategory == cat
        let borderColor: Color = isSelected ? .white.opacity(0.2) : .white.opacity(0.08)
        let bgColor: Color = isSelected ? .white.opacity(0.08) : .white.opacity(0.03)

        return Button {
            selectedCategory = cat
        } label: {
            Text(label)
                .font(.system(size: 12, weight: isSelected ? .semibold : .regular))
                .foregroundStyle(isSelected ? .white : .primary)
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

    private func localizedCategory(_ cat: LaunchItemCategory) -> String {
        switch cat {
        case .custom: L10n.t(L10n.customUser, lang)
        case .thirdParty: L10n.t(L10n.thirdParty, lang)
        case .appleSystem: L10n.t(L10n.appleSystem, lang)
        }
    }
}

private struct LaunchAgentCard: View {
    let item: LaunchItem
    let lang: AILanguage
    let isAnalyzed: Bool
    var isMonitoring: Bool = false

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 6) {
                Circle()
                    .fill(item.isRunning ? .green : .gray.opacity(0.4))
                    .frame(width: 7, height: 7)

                Text(item.shortName)
                    .font(.system(size: 13, weight: .semibold))
                    .lineLimit(1)
            }

            Spacer(minLength: 0)

            VStack(alignment: .leading, spacing: 6) {
                Text(item.vendor)
                    .font(.system(size: 12))
                    .foregroundStyle(.secondary)
                    .lineLimit(1)

                if let date = item.fileDate {
                    Text(date.formatted(date: .abbreviated, time: .omitted))
                        .font(.system(size: 10))
                        .foregroundStyle(.tertiary)
                }

                HStack(spacing: 4) {
                    CategoryBadge(category: item.category, lang: lang)
                    if item.runAtLoad {
                        TagView(text: L10n.t(L10n.autoStart, lang), color: .blue)
                    }
                    if item.keepAlive {
                        TagView(text: L10n.t(L10n.persistent, lang), color: .orange)
                    }
                }
            }
        }
        .cardStyle(isAnalyzed: isAnalyzed, isMonitoring: isMonitoring)
    }
}

struct CategoryBadge: View {
    let category: LaunchItemCategory
    var lang: AILanguage = .english

    private var color: Color {
        switch category {
        case .custom: .blue
        case .thirdParty: .orange
        case .appleSystem: .secondary
        }
    }

    private var short: String {
        switch category {
        case .custom: L10n.t(L10n.customUser, lang)
        case .thirdParty: L10n.t(L10n.thirdParty, lang)
        case .appleSystem: L10n.t(L10n.appleSystem, lang)
        }
    }

    var body: some View {
        Text(short)
            .font(.system(size: 9, weight: .medium))
            .padding(.horizontal, 5)
            .padding(.vertical, 2)
            .background(color.opacity(0.15))
            .foregroundStyle(color)
            .clipShape(RoundedRectangle(cornerRadius: 4))
    }
}

struct TagView: View {
    let text: String
    let color: Color

    var body: some View {
        Text(text)
            .font(.system(size: 9, weight: .medium))
            .padding(.horizontal, 6)
            .padding(.vertical, 3)
            .background(color.opacity(0.12))
            .foregroundStyle(color)
            .clipShape(RoundedRectangle(cornerRadius: 5))
    }
}

// MARK: - Category Help Popover

struct CategoryHelpView: View {
    let lang: AILanguage

    private let columns = Array(repeating: GridItem(.flexible(), spacing: 12), count: 3)

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                Text(L10n.t(L10n.categoryHelp, lang))
                    .font(.headline)

                helpSection(L10n.t(L10n.launchAgents, lang), items: [
                    (L10n.t(L10n.customUser, lang), L10n.t(L10n.customUserDesc, lang), Color.blue),
                    (L10n.t(L10n.thirdParty, lang), L10n.t(L10n.thirdPartyDesc, lang), .orange),
                    (L10n.t(L10n.appleSystem, lang), L10n.t(L10n.appleSystemDesc, lang), .secondary),
                    (L10n.t(L10n.autoStart, lang), L10n.t(L10n.autoStartDesc, lang), .blue),
                    (L10n.t(L10n.persistent, lang), L10n.t(L10n.persistentDesc, lang), .orange),
                ])

                helpSection(L10n.t(L10n.loginItems, lang), items: [
                    ("Login", L10n.t(L10n.loginDesc, lang), .green),
                    (L10n.t(L10n.hidden, lang), L10n.t(L10n.hiddenDesc, lang), .orange),
                ])

                helpSection(L10n.t(L10n.cronJobs, lang), items: [
                    (L10n.t(L10n.cronJob, lang), L10n.t(L10n.cronJobDesc, lang), .cyan),
                ])

                helpSection(L10n.t(L10n.ports, lang), items: [
                    ("LISTEN", L10n.t(L10n.listenDesc, lang), .teal),
                    ("PID", L10n.t(L10n.pidDesc, lang), .secondary),
                ])

                helpSection(L10n.t(L10n.homebrew, lang), items: [
                    (L10n.t(L10n.cask, lang), L10n.t(L10n.caskDesc, lang), .purple),
                    (L10n.t(L10n.formula, lang), L10n.t(L10n.formulaDesc, lang), .secondary),
                ])
            }
            .padding(12)
        }
    }

    private func helpSection(_ title: String, items: [(String, String, Color)]) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(title)
                .font(.system(size: 11, weight: .semibold))
                .foregroundStyle(.tertiary)
                .textCase(.uppercase)

            LazyVGrid(columns: columns, alignment: .leading, spacing: 12) {
                ForEach(Array(items.enumerated()), id: \.offset) { _, item in
                    helpBlock(label: item.0, desc: item.1, color: item.2)
                }
            }
        }
    }

    private func helpBlock(label: String, desc: String, color: Color) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(label)
                .font(.system(size: 11, weight: .medium))
                .padding(.horizontal, 6)
                .padding(.vertical, 2)
                .background(color.opacity(0.15))
                .foregroundStyle(color)
                .clipShape(RoundedRectangle(cornerRadius: 4))

            Text(desc)
                .font(.system(size: 12))
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .padding(12)
        .background(Color.white.opacity(0.03))
        .clipShape(RoundedRectangle(cornerRadius: 10))
        .overlay(
            RoundedRectangle(cornerRadius: 10)
                .strokeBorder(Color.white.opacity(0.08), lineWidth: 1)
        )
    }
}
