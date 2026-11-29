// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Vorssaint

import AppKit

/// What the island's second drop destination does with this drag.
enum NotchDropSecondary: Equatable {
    case uninstall, extract
}

/// A single app dragged onto the island can go to the Shelf or be uninstalled;
/// RAR archives can go to the Shelf or be extracted.
enum NotchAppDropSupport {
    static func secondary(for pasteboard: NSPasteboard, uninstallerAvailable: Bool) -> NotchDropSecondary? {
        if droppedApp(in: pasteboard, uninstallerAvailable: uninstallerAvailable) != nil { return .uninstall }
        return droppedArchives(in: pasteboard).isEmpty ? nil : .extract
    }

    /// Every file in the drag, when all of them are RAR archives.
    static func droppedArchives(in pasteboard: NSPasteboard) -> [URL] {
        guard let urls = pasteboard.readObjects(forClasses: [NSURL.self],
                                                options: [.urlReadingFileURLsOnly: true]) as? [URL],
              !urls.isEmpty, urls.allSatisfy({ $0.pathExtension.lowercased() == "rar" }) else { return [] }
        return urls
    }

    static func droppedApp(in pasteboard: NSPasteboard, uninstallerAvailable: Bool) -> URL? {
        guard uninstallerAvailable,
              let urls = pasteboard.readObjects(forClasses: [NSURL.self],
                                                options: [.urlReadingFileURLsOnly: true]) as? [URL],
              urls.count == 1, let url = urls.first,
              url.pathExtension.lowercased() == "app" else { return nil }
        return url
    }
}
