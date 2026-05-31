import Foundation

enum LaunchAgentService {
    private struct ScanDir {
        let path: String
        let category: LaunchItemCategory
    }

    private static let scanDirs: [ScanDir] = [
        ScanDir(path: NSHomeDirectory() + "/Library/LaunchAgents", category: .custom),
        ScanDir(path: "/Library/LaunchAgents", category: .thirdParty),
        ScanDir(path: "/Library/LaunchDaemons", category: .thirdParty),
        ScanDir(path: "/System/Library/LaunchAgents", category: .appleSystem),
        ScanDir(path: "/System/Library/LaunchDaemons", category: .appleSystem),
    ]

    static func disable(path: String) async -> Bool {
        let escaped = path.replacingOccurrences(of: "'", with: "'\\''")
        _ = try? await ShellService.runShell("launchctl unload '\(escaped)'")
        let check = try? await ShellService.runShell("launchctl unload '\(escaped)' 2>&1; echo $?")
        return check?.trimmingCharacters(in: .whitespacesAndNewlines).hasSuffix("0") ?? false
    }

    static func enable(path: String) async -> Bool {
        let escaped = path.replacingOccurrences(of: "'", with: "'\\''")
        _ = try? await ShellService.runShell("launchctl load '\(escaped)'")
        let check = try? await ShellService.runShell("launchctl load '\(escaped)' 2>&1; echo $?")
        return check?.trimmingCharacters(in: .whitespacesAndNewlines).hasSuffix("0") ?? false
    }

    static func loadAll() async -> [LaunchItem] {
        let runningLabels = await loadRunningLabels()
        var items: [LaunchItem] = []

        for dir in scanDirs {
            let dirItems = scanDirectory(dir.path, category: dir.category, runningLabels: runningLabels)
            items.append(contentsOf: dirItems)
        }

        return items.sorted { $0.label.localizedCaseInsensitiveCompare($1.label) == .orderedAscending }
    }

    private static func loadRunningLabels() async -> Set<String> {
        guard let output = try? await ShellService.runShell("launchctl list 2>/dev/null") else {
            return []
        }

        var labels = Set<String>()
        for line in output.components(separatedBy: "\n").dropFirst() {
            let parts = line.split(separator: "\t", maxSplits: 2)
            if parts.count >= 3 {
                labels.insert(String(parts[2]))
            }
        }
        return labels
    }

    private static func scanDirectory(
        _ path: String,
        category: LaunchItemCategory,
        runningLabels: Set<String>
    ) -> [LaunchItem] {
        let fm = FileManager.default
        guard let files = try? fm.contentsOfDirectory(atPath: path) else { return [] }

        return files
            .filter { $0.hasSuffix(".plist") }
            .compactMap { file -> LaunchItem? in
                let fullPath = (path as NSString).appendingPathComponent(file)
                return parsePlist(at: fullPath, category: category, runningLabels: runningLabels)
            }
    }

    private static func parsePlist(
        at path: String,
        category: LaunchItemCategory,
        runningLabels: Set<String>
    ) -> LaunchItem? {
        guard let data = FileManager.default.contents(atPath: path),
              let plist = try? PropertyListSerialization.propertyList(from: data, format: nil) as? [String: Any]
        else { return nil }

        let label = plist["Label"] as? String ?? URL(fileURLWithPath: path).deletingPathExtension().lastPathComponent
        let programPath = plist["Program"] as? String
        let programArguments = plist["ProgramArguments"] as? [String]
        let runAtLoad = plist["RunAtLoad"] as? Bool ?? false
        let fileDate = (try? FileManager.default.attributesOfItem(atPath: path))?[.modificationDate] as? Date
        let keepAlive: Bool
        if let ka = plist["KeepAlive"] as? Bool {
            keepAlive = ka
        } else if let kaDict = plist["KeepAlive"] as? [String: Any] {
            keepAlive = !kaDict.isEmpty
        } else {
            keepAlive = false
        }

        return LaunchItem(
            label: label,
            path: path,
            category: category,
            isRunning: runningLabels.contains(label),
            runAtLoad: runAtLoad,
            keepAlive: keepAlive,
            programPath: programPath,
            programArguments: programArguments,
            fileDate: fileDate
        )
    }
}
