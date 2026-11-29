// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Vorssaint

import AppKit

/// Opens clipboard history images in Preview.
enum ClipboardPreviewSupport {
    static let previewBundleID = "com.apple.Preview"

    static func title(_ language: AppLanguage) -> String {
        switch language {
        case .es: return "Abrir en Vista Previa"
        case .ptBR: return "Abrir no Pré-Visualização"
        default: return "Open in Preview"
        }
    }

    static let symbol = "arrow.up.forward.app"

    /// Copies the history file into a temporary folder under a readable name,
    /// so Preview shows a sensible title and its edits never reach history.
    static func temporaryCopy(of source: URL, created: Date,
                              fileManager: FileManager = .default) -> URL? {
        guard fileManager.fileExists(atPath: source.path) else { return nil }
        let folder = fileManager.temporaryDirectory
            .appendingPathComponent("ClipboardPreview", isDirectory: true)
        try? fileManager.createDirectory(at: folder, withIntermediateDirectories: true)
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.dateFormat = "yyyy-MM-dd 'at' HH.mm.ss"
        let ext = source.pathExtension.isEmpty ? "png" : source.pathExtension
        var target = folder.appendingPathComponent("Clipboard \(formatter.string(from: created)).\(ext)")
        var counter = 2
        while fileManager.fileExists(atPath: target.path) {
            target = folder.appendingPathComponent(
                "Clipboard \(formatter.string(from: created)) \(counter).\(ext)")
            counter += 1
        }
        do {
            try fileManager.copyItem(at: source, to: target)
            return target
        } catch {
            return nil
        }
    }

    static func openInPreview(_ url: URL) {
        let workspace = NSWorkspace.shared
        guard let preview = workspace.urlForApplication(withBundleIdentifier: previewBundleID) else {
            workspace.open(url)
            return
        }
        let configuration = NSWorkspace.OpenConfiguration()
        configuration.activates = true
        workspace.open([url], withApplicationAt: preview, configuration: configuration)
    }
}
