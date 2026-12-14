// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Vorssaint

import Foundation

/// Pure decisions for the cleaner's System Data search: what macOS files
/// under System Data that can be rebuilt or downloaded again. Caches that
/// Chromium and Electron apps keep in Application Support instead of
/// Caches, the download caches of developer tools in the home folder, and
/// the simulator systems Xcode downloaded with the simulators that use them.
enum SystemDataSupport {
    /// Folders a Chromium based app (a browser, or an Electron app such as
    /// Code or Claude) rebuilds on its own, found next to its "Local State".
    static let appCacheFolders: [String] = [
        "Cache", "Cache.noindex", "Code Cache", "GPUCache", "GrShaderCache",
        "ShaderCache", "DawnGraphiteCache", "DawnWebGPUCache", "GraphiteDawnCache",
        "component_crx_cache", "extensions_crx_cache",
        // Code's compiled scripts of every version it ran and the extension
        // packages it downloaded.
        "CachedData", "CachedExtensionVSIXs",
    ]

    /// The same caches inside a browser profile.
    static let profileCacheFolders: [String] = [
        "Cache", "Code Cache", "GPUCache", "DawnGraphiteCache", "DawnWebGPUCache", "GraphiteDawnCache",
    ]

    /// The file every Chromium user data folder has.
    static let chromiumMarker = "Local State"

    /// Vendors that keep a browser's user data one folder further down:
    /// Google/Chrome, BraveSoftware/Brave-Browser, Arc/User Data.
    static let nestingVendors: Set<String> = ["Google", "BraveSoftware", "Arc", "Chromium"]

    /// Apple's folders in Application Support, which the search never opens:
    /// looking into some of them asks for Contacts, Calendars or Full Disk
    /// Access, and none of them holds a Chromium app.
    static let appleFolders: Set<String> = [
        "AddressBook", "CallHistoryDB", "CallHistoryTransactions", "CloudDocs", "CrashReporter",
        "DifferentialPrivacy", "Dock", "FaceTime", "FileProvider", "Knowledge", "MobileSync",
        "iCloud", "icdd", "Animoji", "AppleMediaServices", "Accounts",
    ]

    /// Whether the search may look inside an Application Support folder.
    static func mayLookInside(_ name: String) -> Bool {
        guard !name.hasPrefix("."), !appleFolders.contains(name) else { return false }
        let lowered = name.lowercased()
        return !lowered.hasPrefix("com.apple") && !lowered.hasPrefix("group.com.apple")
            && !lowered.hasPrefix("systemgroup.com.apple")
    }

    /// Chromium's profile folders: Default, Profile 1, Profile 2… and the
    /// guest and system profiles.
    static func isProfileFolder(_ name: String) -> Bool {
        if ["Default", "Guest Profile", "System Profile"].contains(name) { return true }
        guard name.hasPrefix("Profile ") else { return false }
        let number = name.dropFirst("Profile ".count)
        return !number.isEmpty && number.allSatisfy(\.isNumber)
    }

    /// Download caches of developer tools, relative to the home folder, with
    /// the name shown for each. The tools download again what they miss.
    static let toolCaches: [(path: String, name: String)] = [
        ("/.cache/uv", "uv"),
        ("/.npm/_cacache", "npm"),
        ("/.gradle/caches", "Gradle"),
        ("/.cargo/registry/cache", "Cargo"),
        ("/.bun/install/cache", "Bun"),
        ("/.yarn/berry/cache", "Yarn"),
    ]

    /// Whether one of `roots` holds `path`: the root itself or anything in it.
    static func root(holding path: String, among roots: [String]) -> String? {
        roots.first { path == $0 || path.hasPrefix($0 + "/") }
    }

    /// The roots that hold at least one of `openPaths`: the folders some
    /// running process is using right now.
    static func rootsInUse(_ roots: [String], openPaths: [String]) -> Set<String> {
        var inUse = Set<String>()
        for path in openPaths {
            if let root = root(holding: path, among: roots) { inUse.insert(root) }
        }
        return inUse
    }

    // MARK: - Simulators

    struct SimulatorRuntime: Equatable {
        let identifier: String
        let platform: String
        let version: String
        let build: String
        let runtimeIdentifier: String
        let sizeBytes: Int64
        let deletable: Bool
        let lastUsed: Date?
        let path: String
    }

    struct SimulatorDevice: Equatable {
        let udid: String
        let name: String
        let runtimeIdentifier: String
        let isAvailable: Bool
        let isBooted: Bool
        let dataPath: String?
    }

    /// The simctl inside a developer folder, or nil when there is no Xcode:
    /// asking xcrun instead would pop the Command Line Tools installer.
    static func simctlPath(developerDirectories: [String], fileExists: (String) -> Bool) -> String? {
        developerDirectories
            .map { ($0 as NSString).appendingPathComponent("usr/bin/simctl") }
            .first(where: fileExists)
    }

    /// The JSON object in a tool's output, which may carry a warning line first.
    static func jsonObject(in output: Data) -> [String: Any]? {
        guard let start = output.firstIndex(of: UInt8(ascii: "{")) else { return nil }
        return (try? JSONSerialization.jsonObject(with: output[start...])) as? [String: Any]
    }

    /// `simctl runtime list -j`: the simulator system images, by identifier.
    static func runtimes(fromJSON output: Data) -> [SimulatorRuntime] {
        guard let object = jsonObject(in: output) else { return [] }
        let dates = ISO8601DateFormatter()
        return object.values.compactMap { value -> SimulatorRuntime? in
            guard let entry = value as? [String: Any],
                  let identifier = entry["identifier"] as? String,
                  let runtimeIdentifier = entry["runtimeIdentifier"] as? String else { return nil }
            let size = (entry["sizeBytes"] as? NSNumber)?.int64Value ?? 0
            return SimulatorRuntime(
                identifier: identifier,
                platform: platformName(entry["platformIdentifier"] as? String ?? ""),
                version: entry["version"] as? String ?? "",
                build: entry["build"] as? String ?? "",
                runtimeIdentifier: runtimeIdentifier,
                sizeBytes: max(0, size),
                deletable: entry["deletable"] as? Bool ?? false,
                lastUsed: (entry["lastUsedAt"] as? String).flatMap { dates.date(from: $0) },
                path: entry["path"] as? String ?? "")
        }
        .sorted { ($0.sizeBytes, $0.identifier) > ($1.sizeBytes, $1.identifier) }
    }

    /// `simctl list devices -j`: every simulator, with the runtime it runs.
    static func devices(fromJSON output: Data) -> [SimulatorDevice] {
        guard let byRuntime = jsonObject(in: output)?["devices"] as? [String: Any] else { return [] }
        return byRuntime.flatMap { runtime, value -> [SimulatorDevice] in
            (value as? [[String: Any]] ?? []).compactMap { entry in
                guard let udid = entry["udid"] as? String else { return nil }
                return SimulatorDevice(udid: udid,
                                       name: entry["name"] as? String ?? udid,
                                       runtimeIdentifier: runtime,
                                       isAvailable: entry["isAvailable"] as? Bool ?? true,
                                       isBooted: (entry["state"] as? String) == "Booted",
                                       dataPath: entry["dataPath"] as? String)
            }
        }
        .sorted { $0.udid < $1.udid }
    }

    /// The simulators that go away with a runtime. Only when no other image
    /// carries the same runtime: the simulators then keep running on it.
    static func devices(boundTo runtime: SimulatorRuntime, runtimes: [SimulatorRuntime],
                        devices: [SimulatorDevice]) -> [SimulatorDevice] {
        let shared = runtimes.contains {
            $0.identifier != runtime.identifier && $0.runtimeIdentifier == runtime.runtimeIdentifier
        }
        guard !shared else { return [] }
        return devices.filter { $0.runtimeIdentifier == runtime.runtimeIdentifier }
    }

    /// A simulator's folder: the parent of its data folder.
    static func deviceFolder(of device: SimulatorDevice) -> String? {
        guard let data = device.dataPath, data.hasSuffix("/data") else { return nil }
        let folder = String(data.dropLast("/data".count))
        return folder.hasSuffix("/" + device.udid) ? folder : nil
    }

    static func platformName(_ identifier: String) -> String {
        switch identifier {
        case "com.apple.platform.iphonesimulator": return "iOS"
        case "com.apple.platform.watchsimulator": return "watchOS"
        case "com.apple.platform.appletvsimulator": return "tvOS"
        case "com.apple.platform.xrsimulator": return "visionOS"
        default: return identifier.isEmpty ? "Simulator" : identifier
        }
    }
}
