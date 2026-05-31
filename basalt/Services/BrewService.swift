import Foundation

enum BrewService {
    static func loadAll() async -> [BrewPackage] {
        async let formulae = loadFormulae()
        async let casks = loadCasks()

        return await formulae + casks
    }

    private static func loadFormulae() async -> [BrewPackage] {
        guard let output = try? await ShellService.runShell("/opt/homebrew/bin/brew list --formula --versions 2>/dev/null") else {
            return []
        }

        return output
            .components(separatedBy: "\n")
            .filter { !$0.isEmpty }
            .map { line in
                let parts = line.split(separator: " ", maxSplits: 1)
                let name = String(parts[0])
                let version = parts.count > 1 ? String(parts[1]) : ""
                let pkgPath = "/opt/homebrew/Cellar/\(name)/\(version)"
                let installedDate = (try? FileManager.default.attributesOfItem(atPath: pkgPath))?[.creationDate] as? Date
                return BrewPackage(name: name, version: version, isCask: false, installedDate: installedDate)
            }
    }

    private static func loadCasks() async -> [BrewPackage] {
        guard let output = try? await ShellService.runShell("/opt/homebrew/bin/brew list --cask --versions 2>/dev/null") else {
            return []
        }

        return output
            .components(separatedBy: "\n")
            .filter { !$0.isEmpty }
            .map { line in
                let parts = line.split(separator: " ", maxSplits: 1)
                let name = String(parts[0])
                let version = parts.count > 1 ? String(parts[1]) : ""
                let pkgPath = "/opt/homebrew/Caskroom/\(name)/\(version)"
                let installedDate = (try? FileManager.default.attributesOfItem(atPath: pkgPath))?[.creationDate] as? Date
                return BrewPackage(name: name, version: version, isCask: true, installedDate: installedDate)
            }
    }
}
