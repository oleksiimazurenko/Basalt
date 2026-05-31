import SwiftUI

struct SettingsView: View {
    @Environment(AppState.self) private var appState
    @Environment(MonitorService.self) private var monitorService
    @State private var showApiKey = false
    @State private var selectedPresetID: String?

    private var lang: AILanguage { appState.aiLanguage }

    var body: some View {
        @Bindable var state = appState

        ScrollView {
            VStack(spacing: 16) {
                // MARK: - AI Connection
                VStack(alignment: .leading, spacing: 14) {
                    Label(L10n.t(L10n.aiConnection, lang), systemImage: "bolt.horizontal")
                        .font(.system(size: 13, weight: .semibold))

                    apiKeyFields
                }
                .settingsCard()

                // MARK: - Language
                VStack(alignment: .leading, spacing: 14) {
                    Label(L10n.t(L10n.language, lang), systemImage: "globe")
                        .font(.system(size: 13, weight: .semibold))

                    HStack(spacing: 6) {
                        ForEach(AILanguage.allCases) { language in
                            let isActive = state.aiSettings.languageCode == language.code
                            Button {
                                state.aiSettings.languageCode = language.code
                            } label: {
                                Text(language.code.uppercased())
                                    .font(.system(size: 11, weight: isActive ? .bold : .medium, design: .monospaced))
                                    .foregroundStyle(isActive ? .primary : .secondary)
                                    .padding(.horizontal, 8)
                                    .padding(.vertical, 5)
                                    .background(isActive ? Color.white.opacity(0.08) : Color.clear)
                                    .clipShape(RoundedRectangle(cornerRadius: 6))
                                    .overlay(
                                        RoundedRectangle(cornerRadius: 6)
                                            .strokeBorder(isActive ? Color.white.opacity(0.3) : Color.white.opacity(0.06), lineWidth: 1)
                                    )
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }
                .settingsCard()

                // MARK: - Cache
                VStack(alignment: .leading, spacing: 14) {
                    Label(L10n.t(L10n.cache, lang), systemImage: "internaldrive")
                        .font(.system(size: 13, weight: .semibold))

                    HStack {
                        Text(L10n.t(L10n.cacheSize, lang))
                            .font(.system(size: 12))
                            .foregroundStyle(.secondary)
                        Spacer()
                        Text(formattedCacheSize)
                            .font(.system(size: 12, design: .monospaced))
                            .foregroundStyle(.secondary)
                    }

                    Button(role: .destructive) {
                        appState.clearAICache()
                    } label: {
                        Label(L10n.t(L10n.clearCache, lang), systemImage: "trash")
                            .font(.system(size: 12))
                    }
                    .disabled(appState.aiCache.isEmpty)
                }
                .settingsCard()

                // MARK: - Monitoring
                monitoringSection.settingsCard()
            }
            .padding(24)
            .frame(maxWidth: 560)
        }
        .frame(maxWidth: .infinity)
        .navigationTitle(L10n.t(L10n.settings, lang))
        .onAppear {
            selectedPresetID = AIProviderPreset.presets.first(where: { $0.endpoint == appState.aiSettings.endpoint })?.id
        }
        .onChange(of: appState.aiSettings.endpoint) { _, _ in appState.saveSettings() }
        .onChange(of: appState.aiSettings.apiKey) { _, _ in appState.saveSettings() }
        .onChange(of: appState.aiSettings.model) { _, _ in appState.saveSettings() }
        .onChange(of: appState.aiSettings.languageCode) { _, _ in appState.saveSettings() }
    }

    // MARK: - API Key fields

    @ViewBuilder
    private var apiKeyFields: some View {
        @Bindable var state = appState

        VStack(alignment: .leading, spacing: 10) {
            // Provider presets
            VStack(alignment: .leading, spacing: 6) {
                Text(L10n.t(L10n.quickSetup, lang))
                    .font(.system(size: 10, weight: .medium))
                    .foregroundStyle(.secondary)

                FlowLayout(spacing: 6) {
                    ForEach(AIProviderPreset.presets) { preset in
                        let isActive = selectedPresetID == preset.id
                        Button {
                            selectedPresetID = preset.id
                            state.aiSettings.endpoint = preset.endpoint
                            state.aiSettings.model = preset.defaultModel
                            if preset.apiKeyURL == nil {
                                state.aiSettings.apiKey = "ollama"
                            }
                        } label: {
                            HStack(spacing: 4) {
                                Image(systemName: preset.icon)
                                    .font(.system(size: 10))
                                Text(preset.name)
                                    .font(.system(size: 11, weight: isActive ? .semibold : .medium))
                                    .lineLimit(1)
                            }
                            .fixedSize()
                            .foregroundStyle(isActive ? .white : .secondary)
                            .padding(.horizontal, 8)
                            .padding(.vertical, 5)
                            .background(isActive ? Color.purple.opacity(0.5) : Color.white.opacity(0.04))
                            .clipShape(RoundedRectangle(cornerRadius: 6))
                            .overlay(
                                RoundedRectangle(cornerRadius: 6)
                                    .strokeBorder(isActive ? Color.purple.opacity(0.6) : Color.white.opacity(0.06), lineWidth: 1)
                            )
                        }
                        .buttonStyle(.plain)
                    }
                }

                // Setup steps for selected preset
                if let preset = AIProviderPreset.presets.first(where: { $0.id == selectedPresetID }) {
                    if let keyURL = preset.apiKeyURL {
                        VStack(alignment: .leading, spacing: 5) {
                            setupStepRow(number: "1", content: {
                                Link(destination: URL(string: keyURL)!) {
                                    HStack(spacing: 3) {
                                        Text(L10n.t(L10n.getApiKey, lang))
                                            .underline()
                                        Image(systemName: "arrow.up.right.square")
                                            .font(.system(size: 9))
                                    }
                                    .font(.system(size: 11))
                                    .foregroundStyle(.orange)
                                }
                                .onHover { inside in
                                    if inside { NSCursor.pointingHand.push() } else { NSCursor.pop() }
                                }
                            })
                            setupStepRow(number: "2", content: {
                                Text(L10n.t(L10n.setupStep1, lang))
                                    .font(.system(size: 11))
                                    .foregroundStyle(.secondary)
                            })
                            setupStepRow(number: "3", content: {
                                Text(L10n.t(L10n.setupStep2, lang))
                                    .font(.system(size: 11))
                                    .foregroundStyle(.secondary)
                            })
                        }
                        .padding(10)
                        .background(Color.orange.opacity(0.06))
                        .clipShape(RoundedRectangle(cornerRadius: 8))
                        .overlay(
                            RoundedRectangle(cornerRadius: 8)
                                .strokeBorder(Color.orange.opacity(0.15), lineWidth: 1)
                        )
                    } else {
                        HStack(spacing: 4) {
                            Image(systemName: "checkmark.circle")
                                .font(.system(size: 10))
                                .foregroundStyle(.green)
                            Text(L10n.t(L10n.noKeyNeeded, lang))
                                .font(.system(size: 11))
                                .foregroundStyle(.green.opacity(0.8))
                        }
                        .padding(.top, 2)
                    }
                }
            }

            settingsField(
                title: L10n.t(L10n.endpoint, lang),
                text: $state.aiSettings.endpoint
            )

            VStack(alignment: .leading, spacing: 4) {
                Text(L10n.t(L10n.apiKey, lang))
                    .font(.system(size: 10, weight: .medium))
                    .foregroundStyle(.secondary)
                HStack(spacing: 8) {
                    Group {
                        if showApiKey {
                            TextField("", text: $state.aiSettings.apiKey)
                        } else {
                            SecureField("", text: $state.aiSettings.apiKey)
                        }
                    }
                    .textFieldStyle(.plain)
                    .font(.system(size: 12, design: .monospaced))

                    Button {
                        showApiKey.toggle()
                    } label: {
                        Image(systemName: showApiKey ? "eye.slash" : "eye")
                            .font(.system(size: 12))
                            .foregroundStyle(.secondary)
                    }
                    .buttonStyle(.plain)
                }
                .padding(6)
                .background(Color.white.opacity(0.05))
                .clipShape(RoundedRectangle(cornerRadius: 6))
                .overlay(
                    RoundedRectangle(cornerRadius: 6)
                        .strokeBorder(Color.white.opacity(0.1), lineWidth: 1)
                )
            }

            // Model picker — show preset models or freeform
            VStack(alignment: .leading, spacing: 4) {
                Text(L10n.t(L10n.model, lang))
                    .font(.system(size: 10, weight: .medium))
                    .foregroundStyle(.secondary)

                if let preset = AIProviderPreset.presets.first(where: { $0.id == selectedPresetID }) {
                    FlowLayout(spacing: 6) {
                        ForEach(preset.models, id: \.self) { model in
                            let isActive = state.aiSettings.model == model
                            Button {
                                state.aiSettings.model = model
                            } label: {
                                Text(model)
                                    .font(.system(size: 10, weight: isActive ? .semibold : .regular, design: .monospaced))
                                    .lineLimit(1)
                                    .fixedSize()
                                    .foregroundStyle(isActive ? .white : .secondary)
                                    .padding(.horizontal, 6)
                                    .padding(.vertical, 3)
                                    .background(isActive ? Color.purple.opacity(0.4) : Color.white.opacity(0.04))
                                    .clipShape(RoundedRectangle(cornerRadius: 5))
                                    .overlay(
                                        RoundedRectangle(cornerRadius: 5)
                                            .strokeBorder(isActive ? Color.purple.opacity(0.5) : Color.white.opacity(0.06), lineWidth: 1)
                                    )
                            }
                            .buttonStyle(.plain)
                        }
                    }
                } else {
                    TextField("", text: $state.aiSettings.model)
                        .textFieldStyle(.plain)
                        .font(.system(size: 12, design: .monospaced))
                        .padding(6)
                        .background(Color.white.opacity(0.05))
                        .clipShape(RoundedRectangle(cornerRadius: 6))
                        .overlay(
                            RoundedRectangle(cornerRadius: 6)
                                .strokeBorder(Color.white.opacity(0.1), lineWidth: 1)
                        )
                }
            }
        }
    }

    // MARK: - Monitoring section

    @ViewBuilder
    private var monitoringSection: some View {
        VStack(alignment: .leading, spacing: 14) {
            Label(L10n.t(L10n.monitoring, lang), systemImage: "waveform.path.ecg")
                .font(.system(size: 13, weight: .semibold))

            // Monitor All toggle
            VStack(alignment: .leading, spacing: 4) {
                Toggle(isOn: Binding(
                    get: { monitorService.monitorAllEnabled },
                    set: { newValue in
                        if newValue {
                            monitorService.startMonitoringAll(appState: appState)
                        } else {
                            monitorService.stopMonitoringAll()
                        }
                    }
                )) {
                    Text(L10n.t(L10n.monitorAll, lang))
                        .font(.system(size: 12, weight: .medium))
                }
                .toggleStyle(.switch)
                .controlSize(.small)

                Text(L10n.t(L10n.monitorAllDesc, lang))
                    .font(.system(size: 10))
                    .foregroundStyle(.tertiary)
            }

            // Snapshot interval
            VStack(alignment: .leading, spacing: 4) {
                Text(L10n.t(L10n.snapshotInterval, lang))
                    .font(.system(size: 10, weight: .medium))
                    .foregroundStyle(.secondary)

                HStack(spacing: 6) {
                    ForEach([15.0, 30.0, 60.0, 300.0], id: \.self) { interval in
                        let isActive = monitorService.snapshotIntervalSeconds == interval
                        Button {
                            monitorService.snapshotIntervalSeconds = interval
                        } label: {
                            Text(interval < 60 ? "\(Int(interval))s" : "\(Int(interval / 60))m")
                                .font(.system(size: 11, weight: isActive ? .bold : .medium, design: .monospaced))
                                .foregroundStyle(isActive ? .primary : .secondary)
                                .padding(.horizontal, 8)
                                .padding(.vertical, 5)
                                .background(isActive ? Color.white.opacity(0.08) : Color.clear)
                                .clipShape(RoundedRectangle(cornerRadius: 6))
                                .overlay(
                                    RoundedRectangle(cornerRadius: 6)
                                        .strokeBorder(isActive ? Color.white.opacity(0.3) : Color.white.opacity(0.06), lineWidth: 1)
                                )
                        }
                        .buttonStyle(.plain)
                    }
                }
            }

            // Log storage size
            HStack {
                Text(L10n.t(L10n.logStorageSize, lang))
                    .font(.system(size: 12))
                    .foregroundStyle(.secondary)
                Spacer()
                Text(formattedLogStorageSize)
                    .font(.system(size: 12, design: .monospaced))
                    .foregroundStyle(.secondary)
            }

            // Clear all logs
            Button(role: .destructive) {
                monitorService.clearAllLogs()
            } label: {
                Label(L10n.t(L10n.clearAllLogs, lang), systemImage: "trash")
                    .font(.system(size: 12))
            }
            .disabled(monitorService.sessions.isEmpty)

            // Active monitors list
            let active = monitorService.activeSessions
            if !active.isEmpty {
                VStack(alignment: .leading, spacing: 6) {
                    Text(L10n.t(L10n.activeMonitors, lang))
                        .font(.system(size: 10, weight: .medium))
                        .foregroundStyle(.secondary)

                    ForEach(active, id: \.key) { item in
                        HStack(spacing: 6) {
                            Circle()
                                .fill(.green)
                                .frame(width: 6, height: 6)
                            Text(item.session.displayName)
                                .font(.system(size: 11))
                                .lineLimit(1)
                            Spacer()
                            Text("\(item.session.entries.count) \(L10n.t(L10n.entries, lang))")
                                .font(.system(size: 10, design: .monospaced))
                                .foregroundStyle(.secondary)
                        }
                    }
                }
            }
        }
    }

    // MARK: - Helpers

    private func setupStepRow<C: View>(number: String, @ViewBuilder content: () -> C) -> some View {
        HStack(alignment: .top, spacing: 6) {
            Text(number)
                .font(.system(size: 9, weight: .bold, design: .rounded))
                .foregroundStyle(.orange)
                .frame(width: 16, height: 16)
                .background(Color.orange.opacity(0.15))
                .clipShape(Circle())
            content()
        }
    }

    private func settingsField(title: String, text: Binding<String>) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title)
                .font(.system(size: 10, weight: .medium))
                .foregroundStyle(.secondary)
            TextField("", text: text)
                .textFieldStyle(.plain)
                .font(.system(size: 12, design: .monospaced))
                .padding(6)
                .background(Color.white.opacity(0.05))
                .clipShape(RoundedRectangle(cornerRadius: 6))
                .overlay(
                    RoundedRectangle(cornerRadius: 6)
                        .strokeBorder(Color.white.opacity(0.1), lineWidth: 1)
                )
        }
    }

    private var formattedCacheSize: String {
        let bytes = appState.cacheSizeBytes
        if bytes == 0 { return "0 KB" }
        let formatter = ByteCountFormatter()
        formatter.countStyle = .file
        return formatter.string(fromByteCount: bytes)
    }

    private var formattedLogStorageSize: String {
        let bytes = monitorService.logStorageSizeBytes
        if bytes == 0 { return "0 KB" }
        let formatter = ByteCountFormatter()
        formatter.countStyle = .file
        return formatter.string(fromByteCount: bytes)
    }
}

private extension View {
    func settingsCard() -> some View {
        self
            .padding(16)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Color.white.opacity(0.03))
            .clipShape(RoundedRectangle(cornerRadius: 14))
            .overlay(
                RoundedRectangle(cornerRadius: 14)
                    .strokeBorder(Color.white.opacity(0.08), lineWidth: 1)
            )
    }
}
