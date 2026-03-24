import SwiftUI

struct SettingsView: View {
    @Environment(AppState.self) private var appState
    @State private var showApiKey = false

    private var lang: AILanguage { appState.aiLanguage }

    var body: some View {
        @Bindable var state = appState

        ScrollView {
            VStack(spacing: 16) {
                // MARK: - AI Connection
                VStack(alignment: .leading, spacing: 14) {
                    Label(L10n.t(L10n.aiConnection, lang), systemImage: "bolt.horizontal")
                        .font(.system(size: 13, weight: .semibold))

                    VStack(alignment: .leading, spacing: 10) {
                        settingsField(
                            title: L10n.t(L10n.endpoint, lang),
                            text: $state.aiSettings.endpoint
                        )

                        HStack(spacing: 8) {
                            VStack(alignment: .leading, spacing: 4) {
                                Text(L10n.t(L10n.apiKey, lang))
                                    .font(.system(size: 10, weight: .medium))
                                    .foregroundStyle(.secondary)
                                Group {
                                    if showApiKey {
                                        TextField("", text: $state.aiSettings.apiKey)
                                    } else {
                                        SecureField("", text: $state.aiSettings.apiKey)
                                    }
                                }
                                .textFieldStyle(.plain)
                                .font(.system(size: 12, design: .monospaced))
                            }

                            Button {
                                showApiKey.toggle()
                            } label: {
                                Image(systemName: showApiKey ? "eye.slash" : "eye")
                                    .font(.system(size: 12))
                                    .foregroundStyle(.secondary)
                            }
                            .buttonStyle(.plain)
                        }

                        settingsField(
                            title: L10n.t(L10n.model, lang),
                            text: $state.aiSettings.model
                        )
                    }
                }
                .settingsCard()

                // MARK: - Language
                VStack(alignment: .leading, spacing: 14) {
                    Label(L10n.t(L10n.language, lang), systemImage: "globe")
                        .font(.system(size: 13, weight: .semibold))

                    Picker("", selection: $state.aiSettings.languageCode) {
                        ForEach(AILanguage.allCases) { language in
                            Text(language.flag + " " + language.rawValue)
                                .tag(language.code)
                        }
                    }
                    .labelsHidden()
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
            }
            .padding(24)
            .frame(maxWidth: 560)
        }
        .frame(maxWidth: .infinity)
        .navigationTitle(L10n.t(L10n.settings, lang))
        .onChange(of: appState.aiSettings.endpoint) { _, _ in appState.saveSettings() }
        .onChange(of: appState.aiSettings.apiKey) { _, _ in appState.saveSettings() }
        .onChange(of: appState.aiSettings.model) { _, _ in appState.saveSettings() }
        .onChange(of: appState.aiSettings.languageCode) { _, _ in appState.saveSettings() }
    }

    private func settingsField(title: String, text: Binding<String>) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title)
                .font(.system(size: 10, weight: .medium))
                .foregroundStyle(.secondary)
            TextField("", text: text)
                .textFieldStyle(.plain)
                .font(.system(size: 12, design: .monospaced))
        }
    }

    private var formattedCacheSize: String {
        let bytes = appState.cacheSizeBytes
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
