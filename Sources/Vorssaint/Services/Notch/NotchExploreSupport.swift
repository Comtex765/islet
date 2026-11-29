// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Vorssaint

import AppKit
import SwiftUI

/// One tile in Explore besides the island's own pages: a tool from the menu
/// panel, opened on its own in the island, or Settings.
enum NotchExploreExtra: Hashable {
    case utility(String)
    case panel(PanelSectionID)
    case settings
}

/// The personal build's Explore: no page the home already offers, the menu
/// panel's tools as tiles of their own, and Settings, so Explore is the one
/// menu besides the home page.
enum NotchExploreSupport {
    #if VORSSAINT_PERSONAL
    static let isEnabled = true
    #else
    static let isEnabled = false
    #endif

    /// Pages Explore leaves out: the home and the shortcuts under its player.
    static func hidesModule(_ module: NotchModule, in defaults: UserDefaults = .standard) -> Bool {
        guard isEnabled else { return false }
        let home = NotchHomeSupport.home
        if module == home { return true }
        if home == .music, NotchMusicShortcutSupport.isEnabled,
           NotchMusicShortcutSupport.destinations(in: defaults).contains(module) { return true }
        return false
    }

    private struct Utility {
        let id: String
        let feature: AppFeature
        let visibilityKey: String
    }

    private static let utilities: [Utility] = [
        Utility(id: "uninstaller", feature: .uninstaller, visibilityKey: DefaultsKey.panelUtilityUninstaller),
        Utility(id: "cleaner", feature: .cleaner, visibilityKey: DefaultsKey.panelUtilityCleaner),
        Utility(id: "homebrew", feature: .homebrew, visibilityKey: DefaultsKey.panelUtilityHomebrew),
        Utility(id: "appUpdates", feature: .appUpdates, visibilityKey: DefaultsKey.panelUtilityAppUpdates),
        Utility(id: "cleanURL", feature: .urlCleaner, visibilityKey: DefaultsKey.panelUtilityURLCleaner),
        Utility(id: "portManager", feature: .portManager, visibilityKey: DefaultsKey.panelUtilityPortManager),
    ]

    static func extras(in defaults: UserDefaults = .standard) -> [NotchExploreExtra] {
        let tools = utilities.filter { utility in
            utility.feature.isAvailable(in: defaults)
                && (defaults.object(forKey: utility.visibilityKey) as? Bool ?? true)
        }.map { NotchExploreExtra.utility($0.id) }
        let sections = [PanelSectionID.toggles, .keepAwake, .wallpaper]
            .filter(PanelLayout.isVisibleInPanel).map { NotchExploreExtra.panel($0) }
        return tools + sections + [.settings]
    }

    static func title(_ extra: NotchExploreExtra, language: AppLanguage) -> String {
        let s = L10n.shared.s
        switch extra {
        case .utility(let id):
            switch id {
            case "uninstaller": return s.uninstallerName
            case "cleaner": return s.cleanerName
            case "homebrew": return s.homebrewName
            case "appUpdates": return FeatureStrings.appUpdates(language).pageTitle
            case "cleanURL": return s.urlCleanerName
            case "portManager": return FeatureStrings.portManager(language).title
            default: return id
            }
        case .panel(let section): return section.title(s)
        case .settings: return s.menuSettings
        }
    }

    static func symbol(_ extra: NotchExploreExtra) -> String {
        switch extra {
        case .utility(let id):
            switch id {
            case "uninstaller": return "trash"
            case "cleaner": return "sparkle"
            case "homebrew": return "shippingbox"
            case "appUpdates": return "arrow.down.app"
            case "cleanURL": return "link"
            case "portManager": return "network"
            default: return "wrench.and.screwdriver"
            }
        case .panel(let section): return section.symbolName
        case .settings: return "gearshape"
        }
    }

    static func tint(_ extra: NotchExploreExtra) -> Color {
        switch extra {
        case .utility(let id):
            switch id {
            case "uninstaller": return .red
            case "cleaner": return .purple
            case "homebrew": return .brown
            case "appUpdates": return .blue
            case "cleanURL": return .teal
            default: return .gray
            }
        case .panel: return .orange
        case .settings: return .gray
        }
    }
}
