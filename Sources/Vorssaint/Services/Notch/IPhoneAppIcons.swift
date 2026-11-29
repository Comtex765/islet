// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Vorssaint

import AppKit

/// Icons for notifications that come from the iPhone. iPhone Mirroring
/// registers each iPhone app with LaunchServices as a placeholder bundle; its
/// icon is readable through IconServices even though the folder itself is
/// private. The placeholders are listed from the LaunchServices dump at most
/// every half hour, on the notification queue, and matched by any of the
/// app's localized names.
enum IPhoneAppIcons {
    private static let lock = NSLock()
    private static var paths: [String: String] = [:]
    private static var icons: [String: NSImage] = [:]
    private static var listedAt: TimeInterval?
    private static let maximumAge: TimeInterval = 30 * 60
    private static let tool = "/System/Library/Frameworks/CoreServices.framework/Frameworks/LaunchServices.framework/Support/lsregister"

    static func refreshIfStale() {
        let now = ProcessInfo.processInfo.systemUptime
        guard lock.withLock({ listedAt.map { now - $0 >= maximumAge } ?? true }) else { return }
        lock.withLock { listedAt = now }
        guard let dump = runDump() else { return }
        let found = placeholders(in: dump)
        lock.withLock { paths = found; icons = [:] }
    }

    /// The first label that names an iPhone app, exactly or as a whole word
    /// within it ("LinkedIn, iPhone", "LINKEDIN"). Returns the app's name.
    static func matchingName(_ labels: [String]) -> String? {
        let known = lock.withLock { paths }
        for label in labels {
            if let match = resolve(label, in: known) { return match }
        }
        return nil
    }

    static func icon(named name: String) -> NSImage? {
        lock.lock()
        let known = paths
        lock.unlock()
        guard let match = resolve(name, in: known) else { return nil }
        let matchKey = key(match)
        if let cached = lock.withLock({ icons[matchKey] }) { return cached }
        guard let path = known[matchKey] else { return nil }
        let image = NSWorkspace.shared.icon(forFile: path)
        lock.withLock { icons[matchKey] = image }
        return image
    }

    /// The known name a label stands for: itself, or the longest known name
    /// found in it as a whole word.
    static func resolve(_ label: String, in known: [String: String]) -> String? {
        let wanted = key(label)
        guard !wanted.isEmpty else { return nil }
        if known[wanted] != nil { return label.trimmingCharacters(in: .whitespacesAndNewlines) }
        let words = Set(wanted.components(separatedBy: CharacterSet.alphanumerics.inverted).filter { !$0.isEmpty })
        let candidates = known.keys.filter { name in
            guard name.count >= 3 else { return false }
            let parts = name.components(separatedBy: CharacterSet.alphanumerics.inverted).filter { !$0.isEmpty }
            guard !parts.isEmpty else { return false }
            // Every word of the app's name appears in the label, in order.
            return parts.allSatisfy(words.contains) && wanted.contains(name)
        }
        return candidates.max { $0.count < $1.count }
    }

    private static func key(_ name: String) -> String {
        name.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
    }

    private static func runDump() -> String? {
        let process = Process()
        process.executableURL = URL(fileURLWithPath: tool)
        process.arguments = ["-dump"]
        let output = Pipe()
        process.standardOutput = output
        process.standardError = FileHandle.nullDevice
        do { try process.run() } catch { return nil }
        let data = output.fileHandleForReading.readDataToEndOfFile()
        try? output.fileHandleForReading.close()
        process.waitUntilExit()
        return String(decoding: data, as: UTF8.self)
    }

    /// Name → placeholder bundle path for every iPhone app in the dump.
    static func placeholders(in dump: String) -> [String: String] {
        var result: [String: String] = [:]
        var path: String?
        var names: [String] = []
        func flush() {
            if let path, path.contains("Placeholders-v") {
                for name in names where !name.isEmpty { result[key(name)] = path }
            }
            path = nil
            names = []
        }
        let quoted = try? NSRegularExpression(pattern: #"= "([^"]+)""#)
        for line in dump.split(separator: "\n", omittingEmptySubsequences: false) {
            if line.hasPrefix("----") { flush(); continue }
            if line.hasPrefix("path:") {
                var value = line.dropFirst(5).trimmingCharacters(in: .whitespaces)
                if let range = value.range(of: " (0x", options: .backwards) { value = String(value[..<range.lowerBound]) }
                path = value
            } else if line.hasPrefix("name:") || line.hasPrefix("displayName:") {
                let value = line.split(separator: ":", maxSplits: 1).last.map(String.init) ?? ""
                names.append(value.trimmingCharacters(in: .whitespaces))
            } else if line.hasPrefix("localizedNames:") || line.hasPrefix("localizedShortNames:") {
                let text = String(line)
                let range = NSRange(text.startIndex..., in: text)
                quoted?.enumerateMatches(in: text, range: range) { match, _, _ in
                    guard let match, let value = Range(match.range(at: 1), in: text) else { return }
                    names.append(String(text[value]))
                }
            }
        }
        flush()
        return result
    }
}

/// Personal build: a local note of banners that reached the island without
/// an icon (the app label and title only, never the message), so a missing
/// icon can be traced. Kept in ~/Library/Logs/Vorssaint Personal.
enum NotchNotificationDiagnostics {
    private static var noted = Set<UUID>()

    static func noteMissingIcons(_ items: [NotchSystemNotification]) {
        guard NotchHomeSupport.isEnabled else { return }
        let fresh = items.filter { noted.insert($0.id).inserted }
        guard !fresh.isEmpty else { return }
        let folder = FileManager.default.homeDirectoryForCurrentUser
            .appendingPathComponent("Library/Logs/Vorssaint Personal", isDirectory: true)
        try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let file = folder.appendingPathComponent("notification-icons.log")
        let stamp = ISO8601DateFormatter().string(from: Date())
        let lines = fresh.map { "\(stamp)\tapp=\"\($0.content.app)\"\ttitle=\"\($0.content.title.prefix(60))\"\n" }.joined()
        if let handle = try? FileHandle(forWritingTo: file) {
            handle.seekToEndOfFile()
            handle.write(Data(lines.utf8))
            try? handle.close()
        } else {
            try? Data(lines.utf8).write(to: file)
        }
    }
}
