// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Vorssaint

import AppKit
import ApplicationServices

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

    /// File › New from Clipboard is ⌘N in Preview in every language, so the
    /// item is found by its key rather than its translated title.
    static func isNewFromClipboard(commandCharacter: String?, modifierMask: UInt32?) -> Bool {
        commandCharacter?.uppercased() == "N" && (modifierMask ?? 0) == 0
    }

    /// Asks Preview for File › New from Clipboard, with the image already on
    /// the clipboard. That document has no file yet, so ⌘S opens the save
    /// panel instead of writing over a copy no one can find. Answers false
    /// when Preview is missing, Vorssaint may not use Accessibility, or the
    /// menu item never shows up, so the caller can open a file instead.
    static func openNewFromClipboard(completion: @escaping (Bool) -> Void) {
        let workspace = NSWorkspace.shared
        guard AXIsProcessTrusted(),
              let previewURL = workspace.urlForApplication(withBundleIdentifier: previewBundleID) else {
            completion(false)
            return
        }
        if let running = NSRunningApplication.runningApplications(withBundleIdentifier: previewBundleID)
            .first(where: { !$0.isTerminated }) {
            running.activate()
            pressNewFromClipboard(in: running, attemptsLeft: 10, completion: completion)
            return
        }
        let configuration = NSWorkspace.OpenConfiguration()
        configuration.activates = true
        workspace.openApplication(at: previewURL, configuration: configuration) { app, _ in
            DispatchQueue.main.async {
                guard let app else {
                    completion(false)
                    return
                }
                // A cold Preview builds its menu bar a moment after launch.
                pressNewFromClipboard(in: app, attemptsLeft: 40, completion: completion)
            }
        }
    }

    private static func pressNewFromClipboard(in app: NSRunningApplication, attemptsLeft: Int,
                                              completion: @escaping (Bool) -> Void) {
        if let item = newFromClipboardItem(pid: app.processIdentifier),
           AXUIElementPerformAction(item, kAXPressAction as CFString) == .success {
            completion(true)
            return
        }
        guard attemptsLeft > 1, !app.isTerminated else {
            completion(false)
            return
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.1) {
            pressNewFromClipboard(in: app, attemptsLeft: attemptsLeft - 1, completion: completion)
        }
    }

    /// Looks only at the items of Preview's top level menus (bar, bar item,
    /// menu, item), where File › New from Clipboard lives.
    private static func newFromClipboardItem(pid: pid_t) -> AXUIElement? {
        let application = AXUIElementCreateApplication(pid)
        AXUIElementSetMessagingTimeout(application, 0.35)
        guard let menuBar: AXUIElement = attribute(kAXMenuBarAttribute, of: application) else { return nil }
        let menus: [AXUIElement] = (attribute(kAXChildrenAttribute, of: menuBar) ?? [])
            .flatMap { (attribute(kAXChildrenAttribute, of: $0) ?? []) as [AXUIElement] }
        for menu in menus {
            for item in (attribute(kAXChildrenAttribute, of: menu) ?? []) as [AXUIElement] {
                let character: String? = attribute(kAXMenuItemCmdCharAttribute, of: item)
                let modifiers: NSNumber? = attribute(kAXMenuItemCmdModifiersAttribute, of: item)
                if isNewFromClipboard(commandCharacter: character, modifierMask: modifiers?.uint32Value) {
                    return item
                }
            }
        }
        return nil
    }

    private static func attribute<T>(_ name: String, of element: AXUIElement) -> T? {
        var value: CFTypeRef?
        guard AXUIElementCopyAttributeValue(element, name as CFString, &value) == .success else {
            return nil
        }
        return value as? T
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
