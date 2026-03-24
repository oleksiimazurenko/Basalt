import Foundation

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

    func hash(into hasher: inout Hasher) { hasher.combine(id) }
    static func == (lhs: Self, rhs: Self) -> Bool { lhs.id == rhs.id }
}

struct CronJob: Identifiable, Hashable {
    let id = UUID()
    let schedule: String
    let command: String
    let rawLine: String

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

    func hash(into hasher: inout Hasher) { hasher.combine(id) }
    static func == (lhs: Self, rhs: Self) -> Bool { lhs.id == rhs.id }
}

struct BrewPackage: Identifiable, Hashable {
    let id = UUID()
    let name: String
    let version: String
    let isCask: Bool

    func hash(into hasher: inout Hasher) { hasher.combine(id) }
    static func == (lhs: Self, rhs: Self) -> Bool { lhs.id == rhs.id }
}
