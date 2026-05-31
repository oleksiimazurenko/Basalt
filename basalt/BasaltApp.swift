import SwiftUI
import Observation

struct AISettings: Codable {
    var endpoint: String = "http://localhost:8317/v1/chat/completions"
    var apiKey: String = "openclaw-local-key"
    var model: String = "gemini-2.5-flash"
    var languageCode: String = "uk"

    var language: AILanguage {
        get { AILanguage.allCases.first { $0.code == languageCode } ?? .ukrainian }
        set { languageCode = newValue.code }
    }
}

struct AIProviderPreset: Identifiable {
    let id: String
    let name: String
    let icon: String
    let endpoint: String
    let defaultModel: String
    let models: [String]
    let apiKeyURL: String?

    static let presets: [AIProviderPreset] = [
        AIProviderPreset(
            id: "gemini",
            name: "Google Gemini",
            icon: "sparkle",
            endpoint: "https://generativelanguage.googleapis.com/v1beta/openai/chat/completions",
            defaultModel: "gemini-2.0-flash",
            models: ["gemini-2.0-flash", "gemini-2.5-flash-preview-04-17", "gemini-2.5-pro-preview-03-25"],
            apiKeyURL: "https://aistudio.google.com/apikey"
        ),
        AIProviderPreset(
            id: "anthropic",
            name: "Claude",
            icon: "bubble.left.and.text.bubble.right",
            endpoint: "https://api.anthropic.com/v1/messages",
            defaultModel: "claude-sonnet-4-20250514",
            models: ["claude-sonnet-4-20250514", "claude-haiku-4-20250414"],
            apiKeyURL: "https://console.anthropic.com/settings/keys"
        ),
        AIProviderPreset(
            id: "openai",
            name: "OpenAI",
            icon: "brain",
            endpoint: "https://api.openai.com/v1/chat/completions",
            defaultModel: "gpt-4o-mini",
            models: ["gpt-4o-mini", "gpt-4o", "gpt-4.1-mini", "gpt-4.1"],
            apiKeyURL: "https://platform.openai.com/api-keys"
        ),
        AIProviderPreset(
            id: "ollama",
            name: "Ollama (local)",
            icon: "desktopcomputer",
            endpoint: "http://localhost:11434/v1/chat/completions",
            defaultModel: "llama3.2",
            models: ["llama3.2", "mistral", "gemma2", "qwen2.5"],
            apiKeyURL: nil
        ),
        AIProviderPreset(
            id: "openrouter",
            name: "OpenRouter",
            icon: "arrow.triangle.branch",
            endpoint: "https://openrouter.ai/api/v1/chat/completions",
            defaultModel: "google/gemini-2.0-flash-exp:free",
            models: ["google/gemini-2.0-flash-exp:free", "meta-llama/llama-3.3-70b-instruct:free", "mistralai/mistral-small-3.1-24b-instruct:free"],
            apiKeyURL: "https://openrouter.ai/keys"
        ),
    ]
}

@MainActor @Observable
final class AppState {
    var launchItems: [LaunchItem] = []
    var loginItems: [LoginItem] = []
    var cronJobs: [CronJob] = []
    var ports: [ListeningPort] = []
    var brewPackages: [BrewPackage] = []
    var isLoading = false

    var aiSettings: AISettings = AISettings()
    var aiLanguage: AILanguage {
        get { aiSettings.language }
        set { aiSettings.language = newValue; saveSettings() }
    }
    var aiCache: [String: String] = [:]       // "entity:lang:block" -> text
    var aiLoading: Set<String> = []

    init() {
        loadSettings()
        loadCache()
    }

    // MARK: - Block analysis

    /// Fire-and-forget: starts analysis that continues even if the calling view disappears.
    func scheduleAnalysis(entityKey: String, blocks: [AIAnalysisBlock]) {
        let lang = aiLanguage
        let settings = aiSettings
        for block in blocks {
            let key = cacheKey(entityKey, lang, block.id)
            guard aiCache[key] == nil, !aiLoading.contains(key) else { continue }
            aiLoading.insert(key)
            Task { @MainActor [weak self] in
                guard let self else { return }
                do {
                    let result = try await AIService.analyze(block.prompt, language: lang, brief: true, settings: settings)
                    self.aiCache[key] = result
                    self.saveCache()
                } catch {
                    self.aiCache[key] = "Error: \(error.localizedDescription)"
                }
                self.aiLoading.remove(key)
            }
        }
    }

    func retryBlock(entityKey: String, blockId: String, prompt: String) {
        let lang = aiLanguage
        let settings = aiSettings
        let key = cacheKey(entityKey, lang, blockId)
        aiCache.removeValue(forKey: key)
        aiLoading.insert(key)
        Task { @MainActor [weak self] in
            guard let self else { return }
            do {
                let result = try await AIService.analyze(prompt, language: lang, brief: true, settings: settings)
                self.aiCache[key] = result
                self.saveCache()
            } catch {
                self.aiCache[key] = "Error: \(error.localizedDescription)"
            }
            self.aiLoading.remove(key)
        }
    }

    func blockResult(_ entityKey: String, _ blockId: String, _ lang: AILanguage) -> String? {
        aiCache[cacheKey(entityKey, lang, blockId)]
    }

    func isBlockLoading(_ entityKey: String, _ blockId: String, _ lang: AILanguage) -> Bool {
        aiLoading.contains(cacheKey(entityKey, lang, blockId))
    }

    func isAnalyzed(_ entityKey: String) -> Bool {
        aiCache.keys.contains { $0.hasPrefix(entityKey + ":") }
    }

    func analyzedLanguages(for entityKey: String) -> [AILanguage] {
        let prefix = entityKey + ":"
        var codes = Set<String>()
        for key in aiCache.keys where key.hasPrefix(prefix) {
            let rest = String(key.dropFirst(prefix.count))
            if let idx = rest.firstIndex(of: ":") {
                codes.insert(String(rest[rest.startIndex..<idx]))
            }
        }
        return AILanguage.allCases.filter { codes.contains($0.code) }
    }

    private func cacheKey(_ entity: String, _ lang: AILanguage, _ block: String) -> String {
        "\(entity):\(lang.code):\(block)"
    }

    // MARK: - Persistence

    private static var basaltDir: URL {
        let dir = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("Basalt", isDirectory: true)
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        return dir
    }

    private static var cacheURL: URL {
        basaltDir.appendingPathComponent("ai-cache.json")
    }

    private static var settingsURL: URL {
        basaltDir.appendingPathComponent("ai-settings.json")
    }

    private func saveCache() {
        if let data = try? JSONEncoder().encode(aiCache) {
            try? data.write(to: Self.cacheURL, options: .atomic)
        }
    }

    private func loadCache() {
        if let data = try? Data(contentsOf: Self.cacheURL),
           let cache = try? JSONDecoder().decode([String: String].self, from: data) {
            aiCache = cache
        }
    }

    func saveSettings() {
        if let data = try? JSONEncoder().encode(aiSettings) {
            try? data.write(to: Self.settingsURL, options: .atomic)
        }
    }

    private func loadSettings() {
        if let data = try? Data(contentsOf: Self.settingsURL),
           let settings = try? JSONDecoder().decode(AISettings.self, from: data) {
            aiSettings = settings
        }
    }

    func clearAICache() {
        aiCache.removeAll()
        try? FileManager.default.removeItem(at: Self.cacheURL)
    }

    var cacheSizeBytes: Int64 {
        (try? FileManager.default.attributesOfItem(atPath: Self.cacheURL.path)[.size] as? Int64) ?? 0
    }

    // MARK: - System scan

    func loadAll() async {
        isLoading = true
        async let la = LaunchAgentService.loadAll()
        async let li = LoginItemService.loadAll()
        async let cj = CronService.loadAll()
        async let pt = PortService.loadAll()
        async let bp = BrewService.loadAll()

        launchItems = await la
        loginItems = await li
        cronJobs = await cj
        ports = await pt
        brewPackages = await bp
        isLoading = false
    }
}

// MARK: - AppDelegate

final class AppDelegate: NSObject, NSApplicationDelegate {
    var monitorService: MonitorService?

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
        !(monitorService?.hasActiveSessions ?? false)
    }

    func setupAutoQuit() {
        guard let monitorService else { return }
        Task { @MainActor [weak self] in
            while let self, self.monitorService != nil {
                let hasActive = withObservationTracking {
                    monitorService.hasActiveSessions
                } onChange: { }
                if !hasActive && NSApp.windows.allSatisfy({ !$0.isVisible || $0.className.contains("MenuBarExtra") }) {
                    NSApp.terminate(nil)
                    return
                }
                try? await Task.sleep(for: .milliseconds(500))
            }
        }
    }
}

@main
struct BasaltApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate
    @State private var appState = AppState()
    @State private var monitorService = MonitorService()
    private var menuBarInserted: Binding<Bool> {
        Binding(
            get: { monitorService.hasActiveSessions },
            set: { _ in }
        )
    }

    var body: some Scene {
        Window("Basalt", id: "main") {
            SidebarView()
                .environment(appState)
                .environment(monitorService)
                .task { await appState.loadAll() }
                .frame(minWidth: 800, minHeight: 500)
                .onAppear {
                    appDelegate.monitorService = monitorService
                    appDelegate.setupAutoQuit()
                }
        }
        .windowStyle(.titleBar)
        .defaultSize(width: 1000, height: 650)

        MenuBarExtra(L10n.t(L10n.monitoring, appState.aiLanguage), systemImage: "waveform.badge.magnifyingglass", isInserted: menuBarInserted) {
            MenuBarView(monitorService: monitorService, appState: appState)
        }
    }
}
