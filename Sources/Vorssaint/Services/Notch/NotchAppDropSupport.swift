// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Vorssaint

import AppKit

/// A single app dragged onto the island can go to the Shelf or be uninstalled.
enum NotchAppDropSupport {
    static func droppedApp(in pasteboard: NSPasteboard, uninstallerAvailable: Bool) -> URL? {
        guard uninstallerAvailable,
              let urls = pasteboard.readObjects(forClasses: [NSURL.self],
                                                options: [.urlReadingFileURLsOnly: true]) as? [URL],
              urls.count == 1, let url = urls.first,
              url.pathExtension.lowercased() == "app" else { return nil }
        return url
    }
}
