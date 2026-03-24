import Foundation

enum CronService {
    static func loadAll() async -> [CronJob] {
        guard let output = try? await ShellService.runShell("crontab -l 2>/dev/null") else {
            return []
        }

        return output
            .components(separatedBy: "\n")
            .filter { !$0.isEmpty && !$0.hasPrefix("#") }
            .compactMap(parseLine)
    }

    private static func parseLine(_ line: String) -> CronJob? {
        let trimmed = line.trimmingCharacters(in: .whitespaces)
        let parts = trimmed.split(separator: " ", maxSplits: 5)
        guard parts.count >= 6 else { return nil }

        let schedule = parts[0..<5].joined(separator: " ")
        let command = String(parts[5])

        return CronJob(schedule: schedule, command: command, rawLine: trimmed)
    }
}
