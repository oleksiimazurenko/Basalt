import SwiftUI

enum SidebarSection: String, CaseIterable, Identifiable {
    case launchAgents
    case loginItems
    case cronJobs
    case ports
    case brew
    case settings

    var id: Self { self }

    var icon: String {
        switch self {
        case .launchAgents: "gearshape.2"
        case .loginItems: "person.badge.key"
        case .cronJobs: "clock"
        case .ports: "network"
        case .brew: "cup.and.saucer"
        case .settings: "gearshape"
        }
    }

    var l10nKey: String {
        switch self {
        case .launchAgents: L10n.launchAgents
        case .loginItems: L10n.loginItems
        case .cronJobs: L10n.cronJobs
        case .ports: L10n.ports
        case .brew: L10n.homebrew
        case .settings: L10n.settings
        }
    }

    static var systemSections: [SidebarSection] {
        [.launchAgents, .loginItems, .cronJobs, .ports, .brew]
    }
}

struct SidebarView: View {
    @Environment(AppState.self) private var appState
    @State private var selection: SidebarSection = .launchAgents
    @State private var showHelp = false

    private var lang: AILanguage { appState.aiLanguage }

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                navBar
                contentView
            }
        }
    }

    private var navBar: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                ForEach(SidebarSection.allCases) { section in
                    navItem(section)
                }

                infoButton
                refreshButton
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 10)
        }
    }

    @ViewBuilder
    private var contentView: some View {
        if showHelp {
            CategoryHelpView(lang: lang)
        } else if appState.isLoading && selection != .settings {
            Spacer()
            ProgressView(L10n.t(L10n.scanningSystem, lang))
            Spacer()
        } else {
            switch selection {
            case .launchAgents:
                LaunchAgentsView()
            case .loginItems:
                LoginItemsView()
            case .cronJobs:
                CronJobsView()
            case .ports:
                PortsView()
            case .brew:
                BrewView()
            case .settings:
                SettingsView()
            }
        }
    }

    private func navItem(_ section: SidebarSection) -> some View {
        let isSelected = selection == section && !showHelp
        let borderColor: Color = isSelected ? .white.opacity(0.2) : .white.opacity(0.08)
        let bgColor: Color = isSelected ? .white.opacity(0.08) : .white.opacity(0.03)

        return Button {
            selection = section
            showHelp = false
        } label: {
            HStack(spacing: 6) {
                Image(systemName: section.icon)
                    .font(.system(size: 11))
                    .foregroundStyle(isSelected ? .white : .secondary)

                Text(L10n.t(section.l10nKey, lang))
                    .font(.system(size: 12, weight: isSelected ? .semibold : .regular))
                    .foregroundStyle(isSelected ? .white : .primary)
                    .lineLimit(1)

                let count = badgeCount(for: section)
                if count > 0 {
                    Text("\(count)")
                        .font(.system(size: 10, weight: .medium))
                        .foregroundStyle(.secondary)
                        .monospacedDigit()
                }
            }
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

    private var infoButton: some View {
        let borderColor: Color = showHelp ? .white.opacity(0.2) : .white.opacity(0.08)
        let bgColor: Color = showHelp ? .white.opacity(0.08) : .white.opacity(0.03)

        return Button {
            showHelp.toggle()
        } label: {
            Image(systemName: "questionmark.circle")
                .font(.system(size: 11, weight: .medium))
                .foregroundStyle(showHelp ? .white : .secondary)
                .frame(width: 30, height: 30)
                .background(bgColor)
                .clipShape(RoundedRectangle(cornerRadius: 10))
                .overlay(
                    RoundedRectangle(cornerRadius: 10)
                        .strokeBorder(borderColor, lineWidth: 1)
                )
        }
        .buttonStyle(.plain)
    }

    private var refreshButton: some View {
        Button {
            Task { await appState.loadAll() }
        } label: {
            Image(systemName: "arrow.clockwise")
                .font(.system(size: 11, weight: .medium))
                .foregroundStyle(appState.isLoading ? .tertiary : .secondary)
                .frame(width: 30, height: 30)
                .background(Color.white.opacity(0.03))
                .clipShape(RoundedRectangle(cornerRadius: 10))
                .overlay(
                    RoundedRectangle(cornerRadius: 10)
                        .strokeBorder(Color.white.opacity(0.08), lineWidth: 1)
                )
        }
        .buttonStyle(.plain)
        .disabled(appState.isLoading)
    }

    private func badgeCount(for section: SidebarSection) -> Int {
        switch section {
        case .launchAgents: appState.launchItems.count
        case .loginItems: appState.loginItems.count
        case .cronJobs: appState.cronJobs.count
        case .ports: appState.ports.count
        case .brew: appState.brewPackages.count
        case .settings: 0
        }
    }
}
