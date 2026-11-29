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

    /// The first label that names an iPhone app.
    static func matchingName(_ labels: [String]) -> String? {
        let known = lock.withLock { paths }
        return labels.first { known[key($0)] != nil }
    }

    static func icon(named name: String) -> NSImage? {
        lock.lock()
        if let cached = icons[key(name)] { lock.unlock(); return cached }
        let path = paths[key(name)]
        lock.unlock()
        guard let path else { return nil }
        let image = NSWorkspace.shared.icon(forFile: path)
        lock.withLock { icons[key(name)] = image }
        return image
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
