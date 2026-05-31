import Foundation

enum CronService {
    static func remove(rawLine: String) async -> Bool {
        let escaped = rawLine
            .replacingOccurrences(of: "\\", with: "\\\\")
            .replacingOccurrences(of: "'", with: "'\\''")
        _ = try? await ShellService.runShell("crontab -l 2>/dev/null | grep -vF '\(escaped)' | crontab -")
        let check = try? await ShellService.runShell("crontab -l 2>/dev/null | grep -cF '\(escaped)'")
        return check?.trimmingCharacters(in: .whitespacesAndNewlines) == "0"
    }

    static func loadAll() async -> [CronJob] {
        guard let output = try? await ShellService.runShell("crontab -l 2>/dev/null") else {
            return []
        }

        let crontabDate = (try? FileManager.default.attributesOfItem(atPath: "/var/at/tabs/\(NSUserName())"))?[.modificationDate] as? Date

        return output
            .components(separatedBy: "\n")
            .filter { !$0.isEmpty && !$0.hasPrefix("#") }
            .compactMap { parseLine($0, crontabDate: crontabDate) }
    }

    private static func parseLine(_ line: String, crontabDate: Date?) -> CronJob? {
        let trimmed = line.trimmingCharacters(in: .whitespaces)
        let parts = trimmed.split(separator: " ", maxSplits: 5)
        guard parts.count >= 6 else { return nil }

        let schedule = parts[0..<5].joined(separator: " ")
        let command = String(parts[5])

        return CronJob(schedule: schedule, command: command, rawLine: trimmed, crontabModified: crontabDate)
    }
}
