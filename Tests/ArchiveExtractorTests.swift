// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Vorssaint

import Foundation
import zlib

/// RAR extraction through the system's bsdtar, against archives written here
/// in the stored (uncompressed) RAR 4 format.
enum ArchiveExtractorTests {
    private static func header(_ type: UInt8, _ flags: UInt16, _ body: [UInt8]) -> [UInt8] {
        let size = UInt16(7 + body.count)
        var raw: [UInt8] = [type]
        raw += withUnsafeBytes(of: flags.littleEndian, Array.init)
        raw += withUnsafeBytes(of: size.littleEndian, Array.init)
        raw += body
        let crc = UInt16(truncatingIfNeeded: crc32(0, raw, uInt(raw.count)))
        return withUnsafeBytes(of: crc.littleEndian, Array.init) + raw
    }

    private static func le<T: FixedWidthInteger>(_ value: T) -> [UInt8] {
        withUnsafeBytes(of: value.littleEndian, Array.init)
    }

    static func rar(_ files: [(String, String)]) -> Data {
        var out: [UInt8] = Array("Rar!".utf8) + [0x1A, 0x07, 0x00]
        out += header(0x73, 0, le(UInt16(0)) + le(UInt32(0)))
        for (name, text) in files {
            let data = Array(text.utf8)
            let nameBytes = Array(name.utf8)
            var body = le(UInt32(data.count)) + le(UInt32(data.count)) + [3]
            body += le(UInt32(crc32(0, data, uInt(data.count))))
            body += le(UInt32(0x5A21_0000)) + [20, 0x30]
            body += le(UInt16(nameBytes.count)) + le(UInt32(0o100644)) + nameBytes
            out += header(0x74, 0x8000, body) + data
        }
        out += header(0x7B, 0x4000, [])
        return Data(out)
    }

    private static func path(_ outcome: ArchiveExtractor.Outcome) -> String? {
        if case let .extracted(url) = outcome { return url.standardizedFileURL.path }
        return nil
    }

    static func run(_ suite: TestSuite) {
        let fm = FileManager.default
        let root = fm.temporaryDirectory.appendingPathComponent("ArchiveExtractor-\(UUID().uuidString)")
        defer { try? fm.removeItem(at: root) }
        do {
            try fm.createDirectory(at: root, withIntermediateDirectories: true)
            suite.expect(ArchiveExtractor.canExtract(root.appendingPathComponent("a.RAR"))
                         && !ArchiveExtractor.canExtract(root.appendingPathComponent("a.zip")),
                         "only RAR archives are taken; Archive Utility keeps the rest")

            let single = root.appendingPathComponent("single.rar")
            try rar([("folder/hello.txt", "hola rar\n"), ("folder/two.txt", "dos\n")]).write(to: single)
            let first = ArchiveExtractor.extractNow(single)
            suite.expect(path(first) == root.appendingPathComponent("folder").standardizedFileURL.path,
                         "a single top-level folder lands beside the archive")
            suite.expect((try? String(contentsOf: root.appendingPathComponent("folder/hello.txt"), encoding: .utf8))
                         == "hola rar\n", "extracted contents match the archive")
            let second = ArchiveExtractor.extractNow(single)
            suite.expect(path(second) == root.appendingPathComponent("folder 2").standardizedFileURL.path,
                         "extracting again never overwrites the earlier result")

            let loose = root.appendingPathComponent("loose.rar")
            try rar([("a.txt", "a"), ("b.txt", "b")]).write(to: loose)
            suite.expect(path(ArchiveExtractor.extractNow(loose)) == root.appendingPathComponent("loose").standardizedFileURL.path,
                         "several top-level items are gathered in a folder named after the archive")

            let broken = root.appendingPathComponent("broken.rar")
            try Data("not a rar".utf8).write(to: broken)
            if case .failed = ArchiveExtractor.extractNow(broken) {
                suite.expect(true, "a damaged archive reports a failure")
            } else {
                suite.expect(false, "a damaged archive reports a failure")
            }
            let leftovers = (try? fm.contentsOfDirectory(atPath: root.path))?
                .filter { $0.hasPrefix(".vorssaint-extract-") } ?? ["?"]
            suite.expect(leftovers.isEmpty, "no staging folder is left behind, even after a failure")
        } catch {
            suite.expect(false, "archive extractor fixture: \(error)")
        }
    }
}
