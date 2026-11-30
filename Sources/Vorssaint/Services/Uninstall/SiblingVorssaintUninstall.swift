// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Vorssaint

import AppKit

/// Removes another Vorssaint (the official app, the Developer or the
/// Personal build) from the one that is running. The ordinary uninstaller
/// protects every com.vorssaint identifier, and its leftover scan treats an
/// identifier as a family, so com.vorssaint.utils would also claim
/// com.vorssaint.utils.dev. This path touches only names that match the
/// other app's identifier exactly, and sends everything to the Trash.
enum SiblingVorssaintUninstall {
    static func isEnabled() -> Bool { NotchHomeSupport.isEnabled }

    static func bundleID(of url: URL) -> String? {
        Bundle(url: url)?.bundleIdentifier
    }

    /// Another Vorssaint, never the one running.
    static func isSibling(_ url: URL) -> Bool {
        guard isEnabled(), let id = bundleID(of: url), id.hasPrefix("com.vorssaint."),
              id != Bundle.main.bundleIdentifier,
              url.standardizedFileURL != Bundle.main.bundleURL.standardizedFileURL else { return false }
        // Helpers inside a bundle are not apps of their own.
        return !id.hasSuffix(".fan-control") && !id.hasSuffix(".now-playing")
    }

    static func installedSiblings() -> [InstalledApps.InstalledApp] {
        guard isEnabled() else { return [] }
        let folders = [URL(fileURLWithPath: "/Applications"),
                       FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent("Applications")]
        return folders.flatMap { folder -> [InstalledApps.InstalledApp] in
            let names = (try? FileManager.default.contentsOfDirectory(atPath: folder.path)) ?? []
            return names.filter { $0.hasSuffix(".app") }.map { folder.appendingPathComponent($0) }
                .filter(isSibling)
                .map { url in
                    InstalledApps.InstalledApp(id: url.path, name: url.deletingPathExtension().lastPathComponent,
                                               bundleID: bundleID(of: url), url: url, isSystem: false)
                }
        }
    }

    struct Outcome {
        let removed: Int
        let failed: [String]
    }

    /// The other app's own files, by exact name.
    static func leftovers(for id: String, home: URL = FileManager.default.homeDirectoryForCurrentUser) -> [URL] {
        let library = home.appendingPathComponent("Library")
        var paths = [
            "Preferences/\(id).plist",
            "Application Support/\(id)",
            "Caches/\(id)",
            "HTTPStorages/\(id)",
            "HTTPStorages/\(id).binarycookies",
            "Saved Application State/\(id).savedState",
        ].map { library.appendingPathComponent($0) }
        // Per-host preferences carry the machine's UUID after the identifier;
        // anything else after it (".dev.<UUID>") belongs to another app.
        let byHost = library.appendingPathComponent("Preferences/ByHost")
        let pattern = "^" + NSRegularExpression.escapedPattern(for: id)
            + "\\.[0-9A-Fa-f]{8}-[0-9A-Fa-f]{4}-[0-9A-Fa-f]{4}-[0-9A-Fa-f]{4}-[0-9A-Fa-f]{12}\\.plist$"
        let names = (try? FileManager.default.contentsOfDirectory(atPath: byHost.path)) ?? []
        paths += names.filter { $0.range(of: pattern, options: .regularExpression) != nil }
            .map { byHost.appendingPathComponent($0) }
        return paths.filter { FileManager.default.fileExists(atPath: $0.path) }
    }

    /// Quits the other app, lets it detach itself (login item, helpers,
    /// system settings it holds), then sends its bundle and files to the
    /// Trash and resets its permissions. Runs off the main thread.
    static func uninstall(_ url: URL, completion: @escaping (Outcome) -> Void) {
        guard let id = bundleID(of: url) else { completion(Outcome(removed: 0, failed: [url.path])); return }
        DispatchQueue.global(qos: .userInitiated).async {
            for app in NSRunningApplication.runningApplications(withBundleIdentifier: id) {
                app.terminate()
            }
            let deadline = Date().addingTimeInterval(5)
            while Date() < deadline, !NSRunningApplication.runningApplications(withBundleIdentifier: id).isEmpty {
                Thread.sleep(forTimeInterval: 0.2)
            }
            NSRunningApplication.runningApplications(withBundleIdentifier: id).forEach { $0.forceTerminate() }

            if let executable = Bundle(url: url)?.executableURL {
                run(executable.path, ["--uninstall"], timeout: 30)
            }
            var removed = 0
            var failed: [String] = []
            for item in [url] + leftovers(for: id) {
                do {
                    try FileManager.default.trashItem(at: item, resultingItemURL: nil)
                    removed += 1
                } catch {
                    failed.append(item.lastPathComponent)
                }
            }
            // The preferences daemon still caches the domain; this drops it.
            run("/usr/bin/defaults", ["delete", id], timeout: 10)
            run("/usr/bin/tccutil", ["reset", "All", id], timeout: 10)
            DispatchQueue.main.async { completion(Outcome(removed: removed, failed: failed)) }
        }
    }

    @discardableResult
    private static func run(_ path: String, _ arguments: [String], timeout: TimeInterval) -> Int32 {
        let process = Process()
        process.executableURL = URL(fileURLWithPath: path)
        process.arguments = arguments
        process.standardOutput = FileHandle.nullDevice
        process.standardError = FileHandle.nullDevice
        do { try process.run() } catch { return -1 }
        let deadline = Date().addingTimeInterval(timeout)
        while process.isRunning, Date() < deadline { Thread.sleep(forTimeInterval: 0.1) }
        if process.isRunning { process.terminate() }
        return process.isRunning ? -1 : process.terminationStatus
    }
}
