import Foundation

enum LoginItemService {
    static func loadAll() async -> [LoginItem] {
        let script = """
        tell application "System Events"
            set loginItems to every login item
            set output to ""
            repeat with li in loginItems
                set itemName to name of li
                set itemPath to path of li
                set itemHidden to hidden of li
                set output to output & itemName & "\t" & itemPath & "\t" & (itemHidden as text) & linefeed
            end repeat
            return output
        end tell
        """

        guard let output = try? await ShellService.run(
            "/usr/bin/osascript", arguments: ["-e", script]
        ) else {
            return []
        }

        return output
            .components(separatedBy: "\n")
            .filter { !$0.isEmpty }
            .compactMap(parseLine)
    }

    private static func parseLine(_ line: String) -> LoginItem? {
        let parts = line.components(separatedBy: "\t")
        guard parts.count >= 3 else { return nil }

        let installedDate = (try? FileManager.default.attributesOfItem(atPath: parts[1]))?[.creationDate] as? Date

        return LoginItem(
            name: parts[0],
            path: parts[1],
            hidden: parts[2].lowercased() == "true",
            installedDate: installedDate
        )
    }
}
