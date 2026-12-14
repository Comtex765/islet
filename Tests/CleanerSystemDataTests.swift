// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Vorssaint

import Foundation

/// The cleaner's System Data search: what it reads from simctl, which
/// folders it may open, and which caches it offers or leaves alone.
enum CleanerSystemDataTests {
    static let runtimesJSON = """
    {
      "ACD5DD82-A95C-4DBA-A0BE-07C4CAFBB32E" : {
        "build" : "24B91016s", "deletable" : true,
        "identifier" : "ACD5DD82-A95C-4DBA-A0BE-07C4CAFBB32E",
        "kind" : "Patchable Cryptex Disk Image",
        "path" : "/System/Library/AssetsV2/com_apple_MobileAsset_iOSSimulatorRuntime/246a.asset/AssetData",
        "platformIdentifier" : "com.apple.platform.iphonesimulator",
        "runtimeIdentifier" : "com.apple.CoreSimulator.SimRuntime.iOS-27-2-iPhone19-4",
        "sizeBytes" : 8338867041, "state" : "Ready", "version" : "27.2"
      },
      "F3D1ED6E-04A4-413D-917A-1F6199CAFA6F" : {
        "build" : "24B8117", "deletable" : true,
        "identifier" : "F3D1ED6E-04A4-413D-917A-1F6199CAFA6F",
        "lastUsedAt" : "2026-12-06T12:35:04Z",
        "path" : "/System/Library/AssetsV2/com_apple_MobileAsset_iOSSimulatorRuntime/7a06.asset/AssetData",
        "platformIdentifier" : "com.apple.platform.iphonesimulator",
        "runtimeIdentifier" : "com.apple.CoreSimulator.SimRuntime.iOS-27-2",
        "sizeBytes" : 8315434484, "state" : "Ready", "version" : "27.2"
      },
      "B0000000-0000-0000-0000-000000000000" : {
        "build" : "23A1", "deletable" : false,
        "identifier" : "B0000000-0000-0000-0000-000000000000",
        "platformIdentifier" : "com.apple.platform.watchsimulator",
        "runtimeIdentifier" : "com.apple.CoreSimulator.SimRuntime.watchOS-26-0",
        "sizeBytes" : 100, "version" : "26.0"
      }
    }
    """

    static let devicesJSON = """
    {
      "devices" : {
        "com.apple.CoreSimulator.SimRuntime.iOS-27-2-iPhone19-4" : [
          { "udid" : "A0C413E0-1A87-48F0-8D21-5E194E83F0CE", "name" : "iPhone Duo", "state" : "Shutdown",
            "isAvailable" : true,
            "dataPath" : "/Users/me/Library/Developer/CoreSimulator/Devices/A0C413E0-1A87-48F0-8D21-5E194E83F0CE/data" }
        ],
        "com.apple.CoreSimulator.SimRuntime.iOS-27-2" : [
          { "udid" : "6C660CCC-841F-4D22-A6A6-1516C9EEAF70", "name" : "FotoSwipe iPhone", "state" : "Booted",
            "isAvailable" : true,
            "dataPath" : "/Users/me/Library/Developer/CoreSimulator/Devices/6C660CCC-841F-4D22-A6A6-1516C9EEAF70/data" }
        ],
        "com.apple.CoreSimulator.SimRuntime.iOS-17-0" : [
          { "udid" : "D1", "name" : "Old iPhone", "state" : "Shutdown", "isAvailable" : false,
            "dataPath" : "/Users/me/Library/Developer/CoreSimulator/Devices/D1/data" }
        ]
      }
    }
    """

    static func run(_ suite: TestSuite) {
        let warning = Data("objc[1]: Class X is implemented in both.\n".utf8)
        let runtimes = SystemDataSupport.runtimes(fromJSON: warning + Data(runtimesJSON.utf8))
        suite.expect(runtimes.map(\.identifier) == ["ACD5DD82-A95C-4DBA-A0BE-07C4CAFBB32E",
                                                    "F3D1ED6E-04A4-413D-917A-1F6199CAFA6F",
                                                    "B0000000-0000-0000-0000-000000000000"],
                     "simulator systems read from simctl even after a warning line, the largest first")
        let beta = runtimes[0]
        let regular = runtimes[1]
        suite.expect(beta.platform == "iOS" && beta.version == "27.2" && beta.build == "24B91016s"
                     && beta.sizeBytes == 8_338_867_041 && beta.deletable && beta.lastUsed == nil
                     && beta.path.hasSuffix("/AssetData"),
                     "a system image keeps its name, size and that it was never used")
        suite.expect(regular.lastUsed == ISO8601DateFormatter().date(from: "2026-12-06T12:35:04Z"),
                     "the last use of a system image is read")
        suite.expect(runtimes[2].platform == "watchOS" && !runtimes[2].deletable,
                     "a system image Xcode may not delete says so")
        suite.expect(SystemDataSupport.runtimes(fromJSON: Data("xcrun: error".utf8)).isEmpty,
                     "output with no JSON offers nothing")

        let devices = SystemDataSupport.devices(fromJSON: Data(devicesJSON.utf8))
        suite.expect(devices.count == 3
                     && devices.contains { $0.name == "FotoSwipe iPhone" && $0.isBooted && $0.isAvailable }
                     && devices.contains { $0.udid == "D1" && !$0.isAvailable },
                     "simulators read from simctl with their system, state and availability")
        suite.expect(SystemDataSupport.devices(boundTo: beta, runtimes: runtimes, devices: devices).map(\.name)
                     == ["iPhone Duo"],
                     "a system image takes the simulators that run on it")
        let twin = SystemDataSupport.SimulatorRuntime(
            identifier: "TWIN", platform: "iOS", version: "27.2", build: "24B91016t",
            runtimeIdentifier: beta.runtimeIdentifier, sizeBytes: 1, deletable: true, lastUsed: nil, path: "/x")
        suite.expect(SystemDataSupport.devices(boundTo: beta, runtimes: runtimes + [twin], devices: devices).isEmpty,
                     "simulators stay when another image still runs them")
        suite.expect(SystemDataSupport.deviceFolder(of: devices.first { $0.udid == "D1" }!)
                     == "/Users/me/Library/Developer/CoreSimulator/Devices/D1",
                     "a simulator's folder is the parent of its data")
        let odd = SystemDataSupport.SimulatorDevice(udid: "E1", name: "x", runtimeIdentifier: "r",
                                                    isAvailable: false, isBooted: false,
                                                    dataPath: "/Users/me/Library/Developer/CoreSimulator/Devices/OTHER/data")
        suite.expect(SystemDataSupport.deviceFolder(of: odd) == nil,
                     "a data folder that is not under the simulator's own id is never used")

        let developer = "/Applications/Xcode.app/Contents/Developer"
        let simctl = (developer as NSString).appendingPathComponent("usr/bin/simctl")
        suite.expect(SystemDataSupport.simctlPath(developerDirectories: ["/Library/Developer/CommandLineTools", developer],
                                                  fileExists: { $0 == simctl })
                     == simctl
                     && SystemDataSupport.simctlPath(developerDirectories: ["/Library/Developer/CommandLineTools"],
                                                     fileExists: { _ in false }) == nil,
                     "simctl comes from an Xcode, and without one there is no simulator search")

        suite.expect(["Default", "Profile 1", "Profile 12", "Guest Profile", "System Profile"]
                        .allSatisfy(SystemDataSupport.isProfileFolder)
                     && !["Profile", "Profile x", "Profiles 1", "Default2", "Crashpad"]
                        .contains(where: SystemDataSupport.isProfileFolder),
                     "only Chromium's profile folders count as profiles")
        suite.expect(["Code", "Claude", "BraveSoftware", "Slack"].allSatisfy(SystemDataSupport.mayLookInside)
                     && !["AddressBook", "Knowledge", "MobileSync", "com.apple.TCC", "com.apple.wallpaper",
                          "group.com.apple.notes", ".hidden"].contains(where: SystemDataSupport.mayLookInside),
                     "Apple's folders in Application Support are never opened")

        let support = "/Users/me/Library/Application Support"
        let roots = [support + "/Code", support + "/Claude", "/Users/me/.cache/uv"]
        suite.expect(SystemDataSupport.rootsInUse(roots, openPaths: [
            support + "/Claude/Local Storage/leveldb/LOCK",
            support + "/Code Helper/x",
            "/Users/me/.cache/uv-other/file",
        ]) == [support + "/Claude"],
                     "a folder is in use only when a file inside it is open, not one with a similar name")
    }
}

extension CleanerEligibilityTests {
    /// App caches in a temporary home: offered from closed Chromium apps
    /// and tools, left alone while open, never from Apple's or other folders.
    static func checkSystemData(_ suite: TestSuite, home: URL) throws {
        let manager = FileManager.default
        let support = home.appendingPathComponent("Library/Application Support", isDirectory: true)
        func fill(_ relative: String, under base: URL = support) throws {
            let folder = base.appendingPathComponent(relative, isDirectory: true)
            try manager.createDirectory(at: folder, withIntermediateDirectories: true)
            try Data(repeating: 1, count: 8192).write(to: folder.appendingPathComponent("data"))
        }
        func marker(_ relative: String) throws {
            let folder = support.appendingPathComponent(relative, isDirectory: true)
            try manager.createDirectory(at: folder, withIntermediateDirectories: true)
            try Data("{}".utf8).write(to: folder.appendingPathComponent("Local State"))
        }
        try marker("Code")
        try fill("Code/Cache")
        try fill("Code/CachedData/1234")
        try fill("Code/User/workspaceStorage")
        try fill("Code/Default/Code Cache")
        try marker("BraveSoftware/Brave-Browser")
        try fill("BraveSoftware/Brave-Browser/Profile 2/GPUCache")
        try fill("BraveSoftware/Brave-Browser/Profile 2/History")
        try marker("com.apple.secret")
        try fill("com.apple.secret/Cache")
        try fill("Steam/Cache")
        try fill(".cache/uv", under: home)
        try fill("Vendor/App/Cache")
        try marker("Vendor/App")

        let found = scanAppCaches(excluding: [])
        let titles = Set(found.items.compactMap(\.title))
        suite.expect(titles == ["Code · Cache", "Code · CachedData", "Code · Default · Code Cache",
                                "Brave-Browser · Profile 2 · GPUCache", "uv"] && found.skipped.isEmpty,
                     "closed Chromium apps and tools offer only their caches: \(titles.sorted())")
        suite.expect(found.items.allSatisfy { $0.category == .systemData && $0.recommended && $0.removal == .trash },
                     "app caches start checked and go to the Trash")
        suite.expect(found.items.allSatisfy { canRemove($0) },
                     "every offered cache passes the removal check while its app is closed")

        let claimed = Set([support.appendingPathComponent("Code").standardizedFileURL.path])
        suite.expect(!scanAppCaches(excluding: claimed).items.contains { $0.title?.hasPrefix("Code") == true },
                     "a folder the leftover search claimed is not offered twice")

        let lock = support.appendingPathComponent("Code/Local State")
        let handle = try FileHandle(forReadingFrom: lock)
        let whileOpen = scanAppCaches(excluding: [])
        let codeCache = found.items.first { $0.title == "Code · Cache" }!
        suite.expect(!whileOpen.items.contains { $0.title?.hasPrefix("Code") == true }
                     && whileOpen.skipped == ["Code"],
                     "an app holding its folder open keeps its caches and is named")
        suite.expect(!canRemove(codeCache),
                     "a cache whose app opened since the scan stays in place")
        try handle.close()
        suite.expect(canRemove(codeCache), "once the app closes its cache may go")

        let steam = support.appendingPathComponent("Steam/Cache")
        let apple = support.appendingPathComponent("com.apple.secret/Cache")
        let history = support.appendingPathComponent("BraveSoftware/Brave-Browser/Profile 2/History")
        suite.expect([steam, apple, history].allSatisfy {
            !canRemove(Item(url: $0, category: .systemData, detail: "", recommended: true))
        },
                     "nothing outside the offered caches passes as System Data")
    }
}
