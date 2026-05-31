import Foundation

struct ProcessInfo {
    let fullCommand: String
    let parentChain: String
    let workingDirectory: String
    let openFiles: String
    let deepResearch: String

    var isEmpty: Bool {
        fullCommand.isEmpty && parentChain.isEmpty && workingDirectory.isEmpty
    }
}

enum PortService {
    /// Basic inspection — fast, runs automatically
    static func inspectProcess(pid: String) async -> ProcessInfo {
        guard Int(pid) != nil else { return ProcessInfo(fullCommand: "", parentChain: "", workingDirectory: "", openFiles: "", deepResearch: "") }

        // Full command with wide output
        let cmd = ((try? await ShellService.runShell("ps -ww -p \(pid) -o args= 2>/dev/null")) ?? "")
            .trimmingCharacters(in: .whitespacesAndNewlines)

        // Working directory (deduplicate — lsof returns one line per thread)
        let cwd = ((try? await ShellService.runShell("lsof -d cwd -p \(pid) -Fn 2>/dev/null | grep '^n' | sed 's/^n//' | sort -u | grep -v '^/$' | head -1")) ?? "")
            .trimmingCharacters(in: .whitespacesAndNewlines)

        // Parent chain (up to 4 levels)
        let chain = await buildParentChain(pid: pid, depth: 4)

        // Key open files (scripts, configs)
        let files = ((try? await ShellService.runShell(
            "lsof -p \(pid) -Fn 2>/dev/null | grep '^n' | sed 's/^n//' | grep -E '\\.(js|ts|py|rb|go|rs|json|yaml|yml|toml|lock)$' | head -15"
        )) ?? "").trimmingCharacters(in: .whitespacesAndNewlines)

        return ProcessInfo(
            fullCommand: cmd,
            parentChain: chain,
            workingDirectory: cwd,
            openFiles: files,
            deepResearch: ""
        )
    }

    /// Deep research — more invasive, requires user consent
    static func deepInspect(pid: String, cwd: String) async -> String {
        var sections: [String] = []

        // 1. Full lsof output (network connections)
        if let net = try? await ShellService.runShell("lsof -i -P -n -p \(pid) 2>/dev/null") {
            let trimmed = net.trimmingCharacters(in: .whitespacesAndNewlines)
            if !trimmed.isEmpty { sections.append("=== Network connections ===\n\(trimmed)") }
        }

        // 2. package.json / project config in cwd
        if !cwd.isEmpty {
            let configs = ["package.json", "Cargo.toml", "go.mod", "Gemfile", "pyproject.toml", "docker-compose.yml", "Makefile"]
            for config in configs {
                if let content = try? await ShellService.runShell("head -20 '\(cwd)/\(config)' 2>/dev/null") {
                    let trimmed = content.trimmingCharacters(in: .whitespacesAndNewlines)
                    if !trimmed.isEmpty {
                        sections.append("=== \(config) (first 20 lines) ===\n\(trimmed)")
                    }
                }
            }
        }

        // 3. Environment variables (filtered for useful ones)
        if let env = try? await ShellService.runShell(
            "ps eww -p \(pid) -o command= 2>/dev/null | tr ' ' '\\n' | grep -E '^(NODE_|NPM_|HOME=|PWD=|PORT=|HOST=|PATH=)' | head -10"
        ) {
            let trimmed = env.trimmingCharacters(in: .whitespacesAndNewlines)
            if !trimmed.isEmpty { sections.append("=== Environment hints ===\n\(trimmed)") }
        }

        // 4. Open sockets detail
        if let sockets = try? await ShellService.runShell("lsof -p \(pid) -Fn -i 2>/dev/null | grep '^n' | sed 's/^n//' | head -20") {
            let trimmed = sockets.trimmingCharacters(in: .whitespacesAndNewlines)
            if !trimmed.isEmpty { sections.append("=== Open sockets ===\n\(trimmed)") }
        }

        // 5. All open files (broader)
        if let allFiles = try? await ShellService.runShell("lsof -p \(pid) -Fn 2>/dev/null | grep '^n' | sed 's/^n//' | grep -v '/dev/' | grep -v '/private/var' | head -30") {
            let trimmed = allFiles.trimmingCharacters(in: .whitespacesAndNewlines)
            if !trimmed.isEmpty { sections.append("=== Open files ===\n\(trimmed)") }
        }

        return sections.joined(separator: "\n\n")
    }

    private static func buildParentChain(pid: String, depth: Int) async -> String {
        var chain: [String] = []
        var currentPid = pid

        for _ in 0..<depth {
            guard let ppidStr = try? await ShellService.runShell("ps -p \(currentPid) -o ppid= 2>/dev/null") else { break }
            let ppid = ppidStr.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !ppid.isEmpty, let ppidInt = Int(ppid), ppidInt > 1 else { break }

            guard let parentCmd = try? await ShellService.runShell("ps -ww -p \(ppid) -o args= 2>/dev/null") else { break }
            let cmd = parentCmd.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !cmd.isEmpty else { break }

            let truncated = cmd.count > 200 ? String(cmd.prefix(200)) + "…" : cmd
            chain.append("PID \(ppid): \(truncated)")
            currentPid = ppid
        }

        return chain.joined(separator: "\n")
    }

    static func kill(pid: String) async -> Bool {
        guard let pidInt = Int(pid) else { return false }
        let result = try? await ShellService.runShell("kill \(pidInt)")
        _ = result
        let check = try? await ShellService.runShell("kill -0 \(pidInt) 2>/dev/null; echo $?")
        return check?.trimmingCharacters(in: .whitespacesAndNewlines) != "0"
    }

    static func loadAll() async -> [ListeningPort] {
        guard let output = try? await ShellService.runShell("lsof -i -P -n 2>/dev/null | grep LISTEN") else {
            return []
        }

        let lines = output.components(separatedBy: "\n").filter { !$0.isEmpty }

        // Collect unique PIDs
        var pidSet = Set<String>()
        for line in lines {
            let parts = line.split(separator: " ", omittingEmptySubsequences: true)
            if parts.count >= 9 { pidSet.insert(String(parts[1])) }
        }

        // Resolve start dates per PID concurrently
        var datesByPid: [String: Date] = [:]
        await withTaskGroup(of: (String, Date?).self) { group in
            for pid in pidSet {
                group.addTask { (pid, await processStartDate(pid: pid)) }
            }
            for await (pid, date) in group {
                if let date { datesByPid[pid] = date }
            }
        }

        return lines.compactMap { parseLine($0, datesByPid: datesByPid) }
    }

    private static func processStartDate(pid: String) async -> Date? {
        guard let output = try? await ShellService.runShell("ps -p \(pid) -o lstart= 2>/dev/null") else { return nil }
        let trimmed = output.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return nil }
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.dateFormat = "EEE MMM d HH:mm:ss yyyy"
        // Also try with padded day
        if let date = formatter.date(from: trimmed) { return date }
        formatter.dateFormat = "EEE MMM  d HH:mm:ss yyyy"
        return formatter.date(from: trimmed)
    }

    private static func parseLine(_ line: String, datesByPid: [String: Date]) -> ListeningPort? {
        let parts = line.split(separator: " ", omittingEmptySubsequences: true)
        guard parts.count >= 9 else { return nil }

        let process = String(parts[0])
        let pid = String(parts[1])
        let nameField = String(parts[8])

        let address: String
        let port: String

        if let colonRange = nameField.range(of: ":", options: .backwards) {
            address = String(nameField[nameField.startIndex..<colonRange.lowerBound])
            port = String(nameField[colonRange.upperBound...])
        } else {
            address = nameField
            port = "?"
        }

        return ListeningPort(
            process: process,
            pid: pid,
            port: port,
            address: address,
            rawLine: line,
            processStartDate: datesByPid[pid]
        )
    }
}
