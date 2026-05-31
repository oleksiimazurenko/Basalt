import Foundation

// MARK: - Monitoring types

struct MonitorLogEntry: Identifiable, Codable {
    let id: UUID
    let timestamp: Date
    let source: MonitorSource
    let content: String

    init(id: UUID = UUID(), timestamp: Date = Date(), source: MonitorSource, content: String) {
        self.id = id
        self.timestamp = timestamp
        self.source = source
        self.content = content
    }
}

enum MonitorSource: String, Codable, CaseIterable, Identifiable {
    case unifiedLog
    case openFiles
    case networkActivity
    case processInfo
    case cronExecution
    case brewInfo

    var id: String { rawValue }

    var label: String {
        switch self {
        case .unifiedLog: "Log"
        case .openFiles: "Files"
        case .networkActivity: "Network"
        case .processInfo: "Process"
        case .cronExecution: "Cron"
        case .brewInfo: "Brew"
        }
    }

    var color: String {
        switch self {
        case .unifiedLog: "cyan"
        case .openFiles: "blue"
        case .networkActivity: "green"
        case .processInfo: "orange"
        case .cronExecution: "purple"
        case .brewInfo: "brown"
        }
    }
}

struct MonitorSession: Codable {
    let entityKey: String
    let displayName: String
    var isActive: Bool
    let startedAt: Date
    var entries: [MonitorLogEntry]
    var pid: Int32?
    var processName: String?
}

enum MonitorCapability {
    case fullMonitoring
    case limitedMonitoring
    case logOnly
    case infoOnly
    case unavailable
}

// MARK: - Entity types

enum LaunchItemCategory: String, CaseIterable, Identifiable {
    case custom = "Custom (User)"
    case thirdParty = "Third-party"
    case appleSystem = "Apple System"

    var id: String { rawValue }
}

struct LaunchItem: Identifiable, Hashable {
    let id = UUID()
    let label: String
    let path: String
    let category: LaunchItemCategory
    let isRunning: Bool
    let runAtLoad: Bool
    let keepAlive: Bool
    let programPath: String?
    let programArguments: [String]?
    let fileDate: Date?

    var shortName: String {
        let parts = label.split(separator: ".")
        if parts.count >= 3 {
            return parts.dropFirst(2).joined(separator: ".")
        }
        return label
    }

    var vendor: String {
        let parts = label.split(separator: ".")
        if parts.count >= 2 {
            return String(parts[1])
        }
        return ""
    }

    var summary: String {
        if let args = programArguments, !args.isEmpty {
            let binary = URL(fileURLWithPath: args[0]).lastPathComponent
            return binary
        }
        if let prog = programPath {
            return URL(fileURLWithPath: prog).lastPathComponent
        }
        return label
    }

    func hash(into hasher: inout Hasher) { hasher.combine(id) }
    static func == (lhs: Self, rhs: Self) -> Bool { lhs.id == rhs.id }
}

struct LoginItem: Identifiable, Hashable {
    let id = UUID()
    let name: String
    let path: String
    let hidden: Bool
    let installedDate: Date?

    func hash(into hasher: inout Hasher) { hasher.combine(id) }
    static func == (lhs: Self, rhs: Self) -> Bool { lhs.id == rhs.id }
}

struct CronJob: Identifiable, Hashable {
    let id = UUID()
    let schedule: String
    let command: String
    let rawLine: String
    let crontabModified: Date?

    func hash(into hasher: inout Hasher) { hasher.combine(id) }
    static func == (lhs: Self, rhs: Self) -> Bool { lhs.id == rhs.id }
}

struct ListeningPort: Identifiable, Hashable {
    let id = UUID()
    let process: String
    let pid: String
    let port: String
    let address: String
    let rawLine: String
    let processStartDate: Date?

    func hash(into hasher: inout Hasher) { hasher.combine(id) }
    static func == (lhs: Self, rhs: Self) -> Bool { lhs.id == rhs.id }
}

struct BrewPackage: Identifiable, Hashable {
    let id = UUID()
    let name: String
    let version: String
    let isCask: Bool
    let installedDate: Date?

    func hash(into hasher: inout Hasher) { hasher.combine(id) }
    static func == (lhs: Self, rhs: Self) -> Bool { lhs.id == rhs.id }
}

// MARK: - Monitor capability extensions

extension LaunchItem {
    var monitorCapability: MonitorCapability {
        isRunning ? .fullMonitoring : (programPath != nil ? .limitedMonitoring : .unavailable)
    }
}

extension ListeningPort {
    var monitorCapability: MonitorCapability { .fullMonitoring }
}

extension LoginItem {
    var monitorCapability: MonitorCapability { .limitedMonitoring }
}

extension CronJob {
    var monitorCapability: MonitorCapability { .logOnly }
}

extension BrewPackage {
    var monitorCapability: MonitorCapability { .infoOnly }
}
