// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Vorssaint

import AppKit
import Combine

/// One-step uninstall: pick or drop an app, everything that surely belongs to
/// it is chosen for you, one confirmation, done. Possible matches (same
/// developer or a shared name) stay out unless you tick them in the
/// confirmation, since they can belong to another app. Everything goes to the
/// Trash, as in the full uninstaller.
final class QuickUninstall: ObservableObject {
    static let shared = QuickUninstall()

    private var observation: AnyCancellable?
    /// True from the pick until the removal ends, so the uninstaller views
    /// show progress instead of the checklist quick mode skips.
    @Published private(set) var isActive = false

    private init() {}

    /// Whether picking or dropping an app skips the checklist. On by default.
    static var isEnabled: Bool {
        UserDefaults.standard.object(forKey: DefaultsKey.uninstallerQuickMode) as? Bool ?? true
    }

    /// Starts a quick uninstall. Returns false when the app cannot be taken,
    /// in which case the uninstaller shows why, as it always did.
    @discardableResult
    func start(appURL: URL) -> Bool {
        let uninstaller = AppUninstaller.shared
        guard AppFeature.uninstaller.isAvailable, !uninstaller.isRemoving else { return false }
        if SiblingVorssaintUninstall.isSibling(appURL) { return startSibling(appURL) }
        if case .done = uninstaller.phase { uninstaller.reset() }
        guard uninstaller.select(appURL: appURL) else {
            if let refusal = uninstaller.refusal {
                Self.showRefusal(refusal)
            }
            return false
        }
        isActive = true
        observation?.cancel()
        observation = uninstaller.$phase
            .receive(on: DispatchQueue.main)
            .sink { [weak self] phase in
                switch phase {
                case .results:
                    self?.observation?.cancel()
                    self?.observation = nil
                    // Let the publisher finish before a modal alert spins the run loop.
                    DispatchQueue.main.async { self?.confirm() }
                case .empty:
                    self?.observation?.cancel()
                    self?.observation = nil
                    self?.isActive = false
                default:
                    break
                }
            }
        return true
    }

    private func confirm() {
        let uninstaller = AppUninstaller.shared
        guard uninstaller.phase == .results, let target = uninstaller.target else {
            isActive = false
            return
        }
        guard !uninstaller.homebrewCheckFailed else {
            // Without knowing whether Homebrew owns it, the full view explains
            // and offers a retry; quick mode does not guess.
            isActive = false
            QuickToolHUD.show(icon: "exclamationmark.circle",
                              message: L10n.shared.s.uninstallerSelectionUnavailable)
            return
        }
        let sure = uninstaller.items.filter { $0.confidence == .exact || $0.category == .app }
        let possible = uninstaller.items.filter { !($0.confidence == .exact || $0.category == .app) }
        let text = QuickUninstallStrings.localized(L10n.shared.language)
        let size = ByteCountFormatter.string(fromByteCount: sure.reduce(0) { $0 + $1.size }, countStyle: .file)
        let summary = String(format: text.summaryFormat, sure.filter { $0.category != .app }.count, size)
        let possibleTitle = possible.isEmpty ? nil : String(
            format: text.possibleFormat, possible.count,
            ByteCountFormatter.string(fromByteCount: possible.reduce(0) { $0 + $1.size }, countStyle: .file))

        // The island sits above ordinary windows; close it so nothing covers
        // the question or waits behind it.
        NotchService.shared.collapse()
        QuickUninstallConfirmation.ask(
            name: target.name, icon: target.icon, summary: summary,
            note: uninstaller.homebrewPackage != nil ? text.homebrewNote : nil,
            possibleTitle: possibleTitle) { [weak self] choice in
            guard let self else { return }
            guard choice.confirmed, uninstaller.phase == .results, uninstaller.target == target else {
                uninstaller.reset()
                self.isActive = false
                return
            }
            let chosen = Set((choice.includePossible ? uninstaller.items : sure).map(\.id))
            for item in uninstaller.items {
                uninstaller.setInclude(chosen.contains(item.id), for: item.id)
            }
            self.watchForCompletion(name: target.name)
            if let confirmation = uninstaller.homebrewRemovalConfirmation {
                uninstaller.removeSelectedWithHomebrew(confirmation: confirmation)
            } else {
                uninstaller.removeSelected()
            }
        }
    }

    /// Another Vorssaint: one confirmation, then its own exact-name removal.
    private func startSibling(_ url: URL) -> Bool {
        let text = QuickUninstallStrings.localized(L10n.shared.language)
        let name = url.deletingPathExtension().lastPathComponent
        NotchService.shared.collapse()
        // Asked after the click that chose the app has finished.
        DispatchQueue.main.async {
            QuickUninstallConfirmation.ask(
                name: name, icon: NSWorkspace.shared.icon(forFile: url.path),
                summary: text.siblingSummary, note: nil, possibleTitle: nil) { choice in
                guard choice.confirmed else { return }
                QuickToolHUD.show(icon: "trash", message: String(format: text.siblingRemovingFormat, name))
                SiblingVorssaintUninstall.uninstall(url) { outcome in
                    if outcome.failed.isEmpty {
                        QuickToolHUD.show(icon: "checkmark.circle",
                                          message: String(format: text.siblingDoneFormat, name))
                    } else {
                        QuickToolHUD.show(icon: "exclamationmark.triangle",
                                          message: String(format: text.partialFormat, name, outcome.failed.count),
                                          showsFullMessage: true)
                    }
                }
            }
        }
        return true
    }

    private func watchForCompletion(name: String) {
        observation?.cancel()
        observation = AppUninstaller.shared.$phase
            .receive(on: DispatchQueue.main)
            .sink { [weak self] phase in
                if case .empty = phase { self?.isActive = false }
                guard case let .done(freed, failed) = phase else { return }
                self?.observation?.cancel()
                self?.observation = nil
                self?.isActive = false
                let text = QuickUninstallStrings.localized(L10n.shared.language)
                let size = ByteCountFormatter.string(fromByteCount: freed, countStyle: .file)
                if failed.isEmpty {
                    QuickToolHUD.show(icon: "checkmark.circle",
                                      message: String(format: text.doneFormat, name, size))
                    AppUninstaller.shared.reset()
                } else {
                    QuickToolHUD.show(icon: "exclamationmark.triangle",
                                      message: String(format: text.partialFormat, name, failed.count),
                                      showsFullMessage: true)
                }
            }
    }

    private static func showRefusal(_ refusal: UninstallerSupport.RefusedApp) {
        let alert = NSAlert()
        alert.messageText = refusal.name
        alert.informativeText = refusal.message(L10n.shared.s)
        alert.alertStyle = .warning
        NSApp.activate(ignoringOtherApps: true)
        alert.runModal()
        AppUninstaller.shared.clearRefusal()
    }
}
