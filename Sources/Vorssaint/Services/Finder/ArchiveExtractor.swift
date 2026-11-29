// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Vorssaint

import AppKit

/// Extracts RAR archives with the system's own libarchive (/usr/bin/bsdtar),
/// which macOS's Archive Utility cannot open. Everything else (zip, 7z, tar,
/// gz, xz…) is left to Archive Utility.
///
/// The archive is unpacked into a hidden staging folder beside it, then moved
/// into place: a single top-level item lands next to the archive, several
/// land in a folder named after it. Nothing existing is ever overwritten, and
/// bsdtar already refuses absolute paths and `..` entries.
enum ArchiveExtractor {
    static let tool = URL(fileURLWithPath: "/usr/bin/bsdtar")
    static let extensions: Set<String> = ["rar"]

    static func canExtract(_ url: URL) -> Bool {
        url.isFileURL && extensions.contains(url.pathExtension.lowercased())
    }

    enum Outcome: Equatable {
        case extracted(URL)
        case failed(String)
    }

    /// Unpacks on a background queue and reports on the main queue.
    static func extract(_ archive: URL, completion: @escaping (Outcome) -> Void) {
        DispatchQueue.global(qos: .userInitiated).async {
            let outcome = extractNow(archive)
            DispatchQueue.main.async { completion(outcome) }
        }
    }

    static func extractNow(_ archive: URL, fileManager: FileManager = .default) -> Outcome {
        guard fileManager.isExecutableFile(atPath: tool.path) else { return .failed("bsdtar") }
        let parent = archive.deletingLastPathComponent()
        let staging = parent.appendingPathComponent(".vorssaint-extract-\(UUID().uuidString)", isDirectory: true)
        do {
            try fileManager.createDirectory(at: staging, withIntermediateDirectories: false)
        } catch {
            return .failed(error.localizedDescription)
        }
        defer { try? fileManager.removeItem(at: staging) }

        let process = Process()
        process.executableURL = tool
        process.arguments = ["-x", "-f", archive.path, "-C", staging.path]
        let errors = Pipe()
        process.standardError = errors
        process.standardOutput = FileHandle.nullDevice
        do {
            try process.run()
        } catch {
            return .failed(error.localizedDescription)
        }
        try? errors.fileHandleForWriting.close()
        let errorData = errors.fileHandleForReading.readDataToEndOfFile()
        try? errors.fileHandleForReading.close()
        process.waitUntilExit()
        guard process.terminationStatus == 0 else {
            return .failed(failureReason(String(decoding: errorData, as: UTF8.self)))
        }
        // Archives made on Windows can carry entries with no permissions at
        // all; make sure the owner can open what was just unpacked.
        makeOwnerAccessible(staging, fileManager: fileManager)
        return finalize(staging: staging, archive: archive, fileManager: fileManager)
    }

    /// Moves the staged content into place without overwriting anything.
    static func finalize(staging: URL, archive: URL, fileManager: FileManager = .default) -> Outcome {
        let parent = archive.deletingLastPathComponent()
        let items = ((try? fileManager.contentsOfDirectory(atPath: staging.path)) ?? [])
            .filter { $0 != ".DS_Store" && $0 != "__MACOSX" }
        guard !items.isEmpty else { return .failed("empty") }
        do {
            if items.count == 1 {
                let item = staging.appendingPathComponent(items[0])
                let target = uniqueURL(for: items[0], in: parent, fileManager: fileManager)
                try fileManager.moveItem(at: item, to: target)
                return .extracted(target)
            }
            let folderName = archive.deletingPathExtension().lastPathComponent
            let target = uniqueURL(for: folderName, in: parent, fileManager: fileManager)
            try fileManager.createDirectory(at: target, withIntermediateDirectories: false)
            for name in items {
                try fileManager.moveItem(at: staging.appendingPathComponent(name),
                                         to: target.appendingPathComponent(name))
            }
            return .extracted(target)
        } catch {
            return .failed(error.localizedDescription)
        }
    }

    /// "Name", then "Name 2", "Name 3"… keeping any extension.
    static func uniqueURL(for name: String, in folder: URL, fileManager: FileManager = .default) -> URL {
        var candidate = folder.appendingPathComponent(name)
        guard fileManager.fileExists(atPath: candidate.path) else { return candidate }
        let ext = (name as NSString).pathExtension
        let base = ext.isEmpty ? name : (name as NSString).deletingPathExtension
        var counter = 2
        repeat {
            let numbered = ext.isEmpty ? "\(base) \(counter)" : "\(base) \(counter).\(ext)"
            candidate = folder.appendingPathComponent(numbered)
            counter += 1
        } while fileManager.fileExists(atPath: candidate.path)
        return candidate
    }

    static func failureReason(_ stderr: String) -> String {
        let lowered = stderr.lowercased()
        if lowered.contains("encrypt") || lowered.contains("password") {
            return ArchiveExtractorStrings.localized(L10n.shared.language).encrypted
        }
        let line = stderr.split(separator: "\n").first.map(String.init) ?? stderr
        return line.replacingOccurrences(of: "bsdtar: ", with: "").trimmingCharacters(in: .whitespaces)
    }

    private static func makeOwnerAccessible(_ root: URL, fileManager: FileManager) {
        guard let walker = fileManager.enumerator(at: root, includingPropertiesForKeys: nil) else { return }
        for case let url as URL in walker {
            guard let attributes = try? fileManager.attributesOfItem(atPath: url.path),
                  let type = attributes[.type] as? FileAttributeType, type != .typeSymbolicLink,
                  let mode = (attributes[.posixPermissions] as? NSNumber)?.uint16Value else { continue }
            let wanted = type == .typeDirectory ? mode | 0o700 : mode | 0o600
            if wanted != mode {
                try? fileManager.setAttributes([.posixPermissions: NSNumber(value: wanted)], ofItemAtPath: url.path)
            }
        }
    }
}
