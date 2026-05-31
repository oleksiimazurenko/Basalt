import Foundation

@MainActor @Observable
final class MonitorService {
    var sessions: [String: MonitorSession] = [:]
    var monitorAllEnabled = false
    var snapshotIntervalSeconds: Double = 30
    var maxEntriesPerSession: Int = 5000

    private var logProcesses: [String: Process] = [:]
    private var snapshotTasks: [String: Task<Void, Never>] = [:]
    private var saveCounter = 0

    // MARK: - Public API

    func startMonitoring(entityKey: String, displayName: String, pid: Int32?, processName: String? = nil) {
        guard sessions[entityKey]?.isActive != true else { return }

        var session = sessions[entityKey] ?? MonitorSession(
            entityKey: entityKey,
            displayName: displayName,
            isActive: false,
            startedAt: Date(),
            entries: [],
            pid: pid,
            processName: processName
        )
        session.isActive = true
        session.pid = pid
        session.processName = processName
        sessions[entityKey] = session

        if let pid {
            startLogStream(entityKey: entityKey, pid: pid)
            startSnapshotLoop(entityKey: entityKey, pid: pid)
        }

        throttledSave()
    }

    func stopMonitoring(entityKey: String) {
        guard sessions[entityKey] != nil else { return }
        sessions[entityKey]?.isActive = false

        logProcesses[entityKey]?.terminate()
        logProcesses.removeValue(forKey: entityKey)

        snapshotTasks[entityKey]?.cancel()
        snapshotTasks.removeValue(forKey: entityKey)

        throttledSave()
    }

    func isMonitoring(_ entityKey: String) -> Bool {
        sessions[entityKey]?.isActive == true
    }

    func clearLogs(entityKey: String) {
        sessions[entityKey]?.entries.removeAll()
        throttledSave()
    }

    func clearAllLogs() {
        sessions.removeAll()
        for (key, proc) in logProcesses {
            proc.terminate()
            logProcesses.removeValue(forKey: key)
        }
        for (key, task) in snapshotTasks {
            task.cancel()
            snapshotTasks.removeValue(forKey: key)
        }
        saveSessions()
    }

    func entryCount(for entityKey: String) -> Int {
        sessions[entityKey]?.entries.count ?? 0
    }

    var totalEntryCount: Int {
        sessions.values.reduce(0) { $0 + $1.entries.count }
    }

    var hasActiveSessions: Bool {
        sessions.values.contains { $0.isActive }
    }

    var activeSessions: [(key: String, session: MonitorSession)] {
        sessions.filter { $0.value.isActive }.map { (key: $0.key, session: $0.value) }
    }

    // MARK: - PID Resolution

    func resolvePID(for item: LaunchItem) async -> Int32? {
        // Try launchctl list first
        if let pid = await pidFromLaunchctl(label: item.label) { return pid }
        // Fallback to pgrep
        if let prog = item.programPath {
            let name = URL(fileURLWithPath: prog).lastPathComponent
            return await pidFromPgrep(name: name)
        }
        return nil
    }

    func resolvePID(for item: LoginItem) async -> Int32? {
        let name = URL(fileURLWithPath: item.path).deletingPathExtension().lastPathComponent
        return await pidFromPgrep(name: name)
    }

    // MARK: - Cron Logs

    func fetchCronLogs(entityKey: String, displayName: String, command: String) async {
        var session = sessions[entityKey] ?? MonitorSession(
            entityKey: entityKey,
            displayName: displayName,
            isActive: false,
            startedAt: Date(),
            entries: [],
            pid: nil,
            processName: nil
        )

        let output = (try? await ShellService.runShell(
            "log show --predicate 'process == \"cron\"' --last 24h --style syslog 2>/dev/null | grep -i \"\(command.prefix(40).replacingOccurrences(of: "\"", with: ""))\" | tail -50"
        )) ?? ""

        let lines = output.split(separator: "\n", omittingEmptySubsequences: true)
        if lines.isEmpty {
            session.entries.append(MonitorLogEntry(source: .cronExecution, content: "No cron log entries found in last 24h"))
        } else {
            for line in lines {
                session.entries.append(MonitorLogEntry(source: .cronExecution, content: String(line)))
            }
        }
        sessions[entityKey] = session
        throttledSave()
    }

    // MARK: - Brew Info

    func fetchBrewInfo(entityKey: String, displayName: String, packageName: String, isCask: Bool) async {
        var session = sessions[entityKey] ?? MonitorSession(
            entityKey: entityKey,
            displayName: displayName,
            isActive: false,
            startedAt: Date(),
            entries: [],
            pid: nil,
            processName: nil
        )

        let brewPath = "/opt/homebrew/bin/brew"
        let infoType = isCask ? "--cask" : "--formula"

        let info = (try? await ShellService.runShell("\(brewPath) info \(infoType) \(packageName) 2>/dev/null")) ?? "No info available"
        session.entries.append(MonitorLogEntry(source: .brewInfo, content: info.trimmingCharacters(in: .whitespacesAndNewlines)))

        // Try services info for formulas
        if !isCask {
            let servicesInfo = (try? await ShellService.runShell("\(brewPath) services info \(packageName) 2>/dev/null")) ?? ""
            if !servicesInfo.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                session.entries.append(MonitorLogEntry(source: .brewInfo, content: "--- Services ---\n\(servicesInfo.trimmingCharacters(in: .whitespacesAndNewlines))"))
            }
        }

        sessions[entityKey] = session
        throttledSave()
    }

    // MARK: - Monitor All

    func startMonitoringAll(appState: AppState) {
        monitorAllEnabled = true
        saveSettings()

        for item in appState.launchItems where item.isRunning {
            let key = "launch:\(item.label)"
            if !isMonitoring(key) {
                Task {
                    let pid = await resolvePID(for: item)
                    startMonitoring(entityKey: key, displayName: item.shortName, pid: pid, processName: item.summary)
                }
            }
        }

        for port in appState.ports {
            let key = "port:\(port.process):\(port.port)"
            if !isMonitoring(key) {
                startMonitoring(entityKey: key, displayName: "\(port.process):\(port.port)", pid: Int32(port.pid) ?? nil, processName: port.process)
            }
        }
    }

    func stopMonitoringAll() {
        monitorAllEnabled = false
        saveSettings()

        for key in sessions.keys where sessions[key]?.isActive == true {
            stopMonitoring(entityKey: key)
        }
    }

    // MARK: - Analyze Logs via AI

    func analyzeLogEntries(entityKey: String, appState: AppState) {
        guard let session = sessions[entityKey] else { return }
        let last200 = session.entries.suffix(200)
        let logText = last200.map { "[\($0.source.label)] \($0.content)" }.joined(separator: "\n")

        let analysisBlocks = [
            AIAnalysisBlock(
                id: "monitor_summary",
                titleKey: L10n.purpose,
                icon: "doc.text.magnifyingglass",
                color: .blue,
                prompt: """
                Summarize the activity from these monitoring logs. What is this process doing? \
                Any patterns of interest? \
                Logs:\n\(logText)
                """
            ),
            AIAnalysisBlock(
                id: "monitor_security",
                titleKey: L10n.safetyAssessment,
                icon: "shield.checkered",
                color: .green,
                prompt: """
                Analyze these monitoring logs for security concerns. Any suspicious network connections, \
                unusual file access, or unexpected behavior? \
                Logs:\n\(logText)
                """
            ),
        ]

        let monitorEntityKey = "monitor:\(entityKey)"
        // Clear previous analysis
        let prefix = monitorEntityKey + ":"
        for key in appState.aiCache.keys where key.hasPrefix(prefix) {
            appState.aiCache.removeValue(forKey: key)
        }

        appState.scheduleAnalysis(entityKey: monitorEntityKey, blocks: analysisBlocks)
    }

    // MARK: - Persistence

    init() {
        loadSessions()
        loadSettings()
        // Restart active sessions
        for (key, session) in sessions where session.isActive {
            if let pid = session.pid {
                startLogStream(entityKey: key, pid: pid)
                startSnapshotLoop(entityKey: key, pid: pid)
            }
        }
    }

    private static var basaltDir: URL {
        let dir = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("Basalt", isDirectory: true)
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        return dir
    }

    private static var sessionsURL: URL {
        basaltDir.appendingPathComponent("monitor-sessions.json")
    }

    private static var settingsURL: URL {
        basaltDir.appendingPathComponent("monitor-settings.json")
    }

    var logStorageSizeBytes: Int64 {
        (try? FileManager.default.attributesOfItem(atPath: Self.sessionsURL.path)[.size] as? Int64) ?? 0
    }

    private func saveSessions() {
        if let data = try? JSONEncoder().encode(sessions) {
            try? data.write(to: Self.sessionsURL, options: .atomic)
        }
    }

    private func loadSessions() {
        if let data = try? Data(contentsOf: Self.sessionsURL),
           let decoded = try? JSONDecoder().decode([String: MonitorSession].self, from: data) {
            sessions = decoded
        }
    }

    private struct MonitorSettings: Codable {
        var monitorAllEnabled: Bool
        var snapshotIntervalSeconds: Double
        var maxEntriesPerSession: Int
    }

    private func saveSettings() {
        let settings = MonitorSettings(
            monitorAllEnabled: monitorAllEnabled,
            snapshotIntervalSeconds: snapshotIntervalSeconds,
            maxEntriesPerSession: maxEntriesPerSession
        )
        if let data = try? JSONEncoder().encode(settings) {
            try? data.write(to: Self.settingsURL, options: .atomic)
        }
    }

    private func loadSettings() {
        if let data = try? Data(contentsOf: Self.settingsURL),
           let settings = try? JSONDecoder().decode(MonitorSettings.self, from: data) {
            monitorAllEnabled = settings.monitorAllEnabled
            snapshotIntervalSeconds = settings.snapshotIntervalSeconds
            maxEntriesPerSession = settings.maxEntriesPerSession
        }
    }

    private func throttledSave() {
        saveCounter += 1
        if saveCounter >= 100 {
            saveCounter = 0
            saveSessions()
        }
    }

    // MARK: - Log Stream (via Process)

    private func startLogStream(entityKey: String, pid: Int32) {
        let process = Process()
        let pipe = Pipe()

        process.executableURL = URL(fileURLWithPath: "/usr/bin/log")
        process.arguments = ["stream", "--predicate", "processID == \(pid)", "--style", "syslog"]
        process.standardOutput = pipe
        process.standardError = FileHandle.nullDevice

        let handle = pipe.fileHandleForReading
        let key = entityKey

        handle.readabilityHandler = { [weak self] fh in
            let data = fh.availableData
            guard !data.isEmpty, let line = String(data: data, encoding: .utf8) else { return }

            let lines = line.split(separator: "\n", omittingEmptySubsequences: true)
            Task { @MainActor [weak self] in
                guard let self else { return }
                for l in lines {
                    let trimmed = String(l).trimmingCharacters(in: .whitespacesAndNewlines)
                    guard !trimmed.isEmpty, !trimmed.hasPrefix("Filtering") else { continue }
                    self.appendEntry(entityKey: key, source: .unifiedLog, content: trimmed)
                }
            }
        }

        do {
            try process.run()
            logProcesses[entityKey] = process
        } catch {
            appendEntry(entityKey: entityKey, source: .unifiedLog, content: "Failed to start log stream: \(error.localizedDescription)")
        }
    }

    // MARK: - Periodic Snapshot (lsof)

    private func startSnapshotLoop(entityKey: String, pid: Int32) {
        let task = Task { [weak self] in
            while !Task.isCancelled {
                guard let self else { return }
                let interval = self.snapshotIntervalSeconds

                // lsof snapshot
                let lsofOutput = (try? await ShellService.runShell("lsof -p \(pid) 2>/dev/null | head -80")) ?? ""
                if !lsofOutput.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                    // Parse network vs files
                    let lines = lsofOutput.split(separator: "\n", omittingEmptySubsequences: true)
                    var networkLines: [String] = []
                    var filePaths: [String] = []

                    for line in lines.dropFirst() { // skip header
                        let str = String(line)
                        if str.contains("TCP") || str.contains("UDP") || str.contains("IPv") {
                            networkLines.append(str)
                        } else {
                            // Extract file path (NAME column — last field in lsof output)
                            let cols = str.split(separator: " ", maxSplits: 8, omittingEmptySubsequences: true)
                            if cols.count >= 9 {
                                let name = String(cols[8])
                                // Skip generic/uninteresting entries
                                if name == "/" || name == "/dev/null" { continue }
                                filePaths.append(name)
                            }
                        }
                    }

                    if !networkLines.isEmpty {
                        await MainActor.run {
                            self.appendEntry(entityKey: entityKey, source: .networkActivity, content: networkLines.joined(separator: "\n"))
                        }
                    }
                    if !filePaths.isEmpty {
                        // Deduplicate and format
                        let unique = Array(Set(filePaths)).sorted()
                        let summary = "\(unique.count) files:\n" + unique.joined(separator: "\n")
                        await MainActor.run {
                            self.appendEntry(entityKey: entityKey, source: .openFiles, content: summary)
                        }
                    }
                }

                try? await Task.sleep(for: .seconds(interval))
            }
        }
        snapshotTasks[entityKey] = task
    }

    // MARK: - Helpers

    private func appendEntry(entityKey: String, source: MonitorSource, content: String) {
        guard sessions[entityKey] != nil else { return }
        let entry = MonitorLogEntry(source: source, content: content)
        sessions[entityKey]?.entries.append(entry)

        // Ring buffer — evict oldest if over cap
        if let count = sessions[entityKey]?.entries.count, count > maxEntriesPerSession {
            let overflow = count - maxEntriesPerSession
            sessions[entityKey]?.entries.removeFirst(overflow)
        }

        throttledSave()
    }

    private func pidFromLaunchctl(label: String) async -> Int32? {
        guard let output = try? await ShellService.runShell("launchctl list \"\(label)\" 2>/dev/null") else { return nil }
        // Parse PID from launchctl list output — first line with "PID" = value
        for line in output.split(separator: "\n") {
            let trimmed = line.trimmingCharacters(in: .whitespaces)
            if trimmed.hasPrefix("\"PID\"") || trimmed.hasPrefix("PID") {
                let parts = trimmed.split(separator: "=").map { $0.trimmingCharacters(in: .whitespaces.union(.init(charactersIn: "\";"))) }
                if parts.count >= 2, let pid = Int32(parts[1]) { return pid }
            }
        }
        // Fallback: try parsing first number after label
        let lines = output.split(separator: "\n")
        for line in lines {
            let cols = line.split(separator: "\t")
            if cols.count >= 3, cols[2].trimmingCharacters(in: .whitespaces) == label {
                if let pid = Int32(cols[0].trimmingCharacters(in: .whitespaces)), pid > 0 {
                    return pid
                }
            }
        }
        return nil
    }

    private func pidFromPgrep(name: String) async -> Int32? {
        guard let output = try? await ShellService.runShell("pgrep -x \"\(name)\" 2>/dev/null") else { return nil }
        let trimmed = output.trimmingCharacters(in: .whitespacesAndNewlines)
        return Int32(trimmed.split(separator: "\n").first.map(String.init) ?? "")
    }
}
