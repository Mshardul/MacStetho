import Darwin
import Foundation
import MacStethoCore

/// Reads the three launch folders. Checked by hand, never by tests.
///
/// From each file only the label, the executable's name and its owning app are kept. Arguments, paths and every
/// other key are dropped as soon as the item is built.
public struct SystemStartupReader: StartupReading {
    /// A reader of this Mac's launch folders.
    public init() {}

    /// The items that start on their own, with the disabled ones marked off.
    ///
    /// Throws `ReadError.unavailable` only when no folder could be listed at all.
    public func items() async throws -> StartupSnapshot {
        let folders: [(path: String, source: StartupSource)] = [
            (NSHomeDirectory() + "/Library/LaunchAgents", .user),
            ("/Library/LaunchAgents", .allUsers),
            ("/Library/LaunchDaemons", .system),
        ]
        let openApps = Self.openApps()
        let disabled = Self.disabledLabels()
        var items: [StartupItem] = []
        var unreadable = 0
        var listed = 0
        for folder in folders {
            guard let files = try? FileManager.default.contentsOfDirectory(atPath: folder.path) else { continue }
            listed += 1
            for file in files where file.hasSuffix(".plist") {
                switch Self.read("\(folder.path)/\(file)", source: folder.source, openApps: openApps, off: disabled) {
                case .item(let item): items.append(item)
                case .skipped: break
                case .unreadable: unreadable += 1
                }
            }
        }
        guard listed > 0 else { throw ReadError.unavailable }
        return StartupSnapshot(items: items, unreadable: unreadable, takenAt: Date())
    }

    private enum Outcome {
        case item(StartupItem)
        case skipped, unreadable
    }

    private static func read(_ path: String, source: StartupSource, openApps: Set<String>, off: Set<String>) -> Outcome
    {
        guard let data = FileManager.default.contents(atPath: path),
            let plist = try? PropertyListSerialization.propertyList(from: data, format: nil) as? [String: Any],
            let label = plist["Label"] as? String, !label.isEmpty
        else { return .unreadable }
        let startsByItself = (plist["RunAtLoad"] as? Bool) == true || plist["KeepAlive"] != nil
        guard startsByItself else { return .skipped }
        let program = (plist["Program"] as? String) ?? (plist["ProgramArguments"] as? [String])?.first
        let place = program.flatMap(ExecutablePlace.init(path:))
        return .item(
            StartupItem(
                id: label, name: place?.name ?? label, owner: ProcessListing.owner(of: place, openApps: openApps),
                source: source, isOn: source != .user || !off.contains(label),
                programExists: program.map { FileManager.default.fileExists(atPath: $0) },
                executableName: place?.name))
    }

    /// The bundle keys of the apps whose main program runs now.
    private static func openApps() -> Set<String> {
        guard let numbers = try? LibProc.allProcessNumbers() else { return [] }
        return Set(
            numbers.compactMap { LibProc.executablePath($0).flatMap(ExecutablePlace.init(path:))?.mainProgramOf })
    }

    /// Labels the user's domain has disabled, from `launchctl print-disabled`.
    private static func disabledLabels() -> Set<String> {
        let process = Process()
        process.executableURL = URL(filePath: "/bin/launchctl")
        process.arguments = ["print-disabled", "gui/\(getuid())"]
        let pipe = Pipe()
        process.standardOutput = pipe
        process.standardError = FileHandle.nullDevice
        guard (try? process.run()) != nil else { return [] }
        let output = pipe.fileHandleForReading.readDataToEndOfFile()
        process.waitUntilExit()
        guard process.terminationStatus == 0, let text = String(data: output, encoding: .utf8) else { return [] }
        // Lines look like: "com.example.agent" => disabled
        return Set(
            text.split(separator: "\n").compactMap { line -> String? in
                guard line.contains("=> disabled") || line.contains("=> true") else { return nil }
                let parts = line.split(separator: "\"")
                return parts.count >= 2 ? String(parts[1]) : nil
            })
    }
}
