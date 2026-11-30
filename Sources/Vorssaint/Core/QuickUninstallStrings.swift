// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Vorssaint

/// Labels for the one-step uninstall.
struct QuickUninstallStrings {
    let quickModeTitle: String
    let quickModeCaption: String
    let titleFormat: String
    let summaryFormat: String
    let possibleFormat: String
    let homebrewNote: String
    let remove: String
    let doneFormat: String
    let partialFormat: String
    let dropTitle: String
    let siblingSummary: String
    let siblingRemovingFormat: String
    let siblingDoneFormat: String

    static func localized(_ language: AppLanguage) -> QuickUninstallStrings {
        language == .es ? spanish : english
    }

    static let english = QuickUninstallStrings(
        quickModeTitle: "Quick uninstall",
        quickModeCaption: "Choosing or dropping an app selects all of its files and asks once, without the checklist.",
        titleFormat: "Uninstall %@?",
        summaryFormat: "The app and %d related items (%@) will be moved to the Trash.",
        possibleFormat: "Also include %d possible matches (%@)",
        homebrewNote: "Homebrew installed this app, so Homebrew will remove it.",
        remove: "Move to Trash",
        doneFormat: "%@ uninstalled · %@ freed",
        partialFormat: "%@ uninstalled, but %d items could not be moved",
        dropTitle: "Uninstall",
        siblingSummary: "The app, its settings, caches and permissions will be moved to the Trash. The Vorssaint you are using is not touched.",
        siblingRemovingFormat: "Removing %@…",
        siblingDoneFormat: "%@ removed")

    static let spanish = QuickUninstallStrings(
        quickModeTitle: "Desinstalación rápida",
        quickModeCaption: "Al elegir o soltar una app se marcan todos sus archivos y solo se pide una confirmación, sin la lista.",
        titleFormat: "¿Desinstalar %@?",
        summaryFormat: "La app y %d elementos relacionados (%@) se moverán a la Papelera.",
        possibleFormat: "Incluir también %d coincidencias posibles (%@)",
        homebrewNote: "Esta app la instaló Homebrew, así que Homebrew la eliminará.",
        remove: "Mover a la Papelera",
        doneFormat: "%@ desinstalada · %@ liberados",
        partialFormat: "%@ desinstalada, pero %d elementos no se pudieron mover",
        dropTitle: "Desinstalar",
        siblingSummary: "La app, sus ajustes, cachés y permisos irán a la Papelera. La Vorssaint que estás usando no se toca.",
        siblingRemovingFormat: "Quitando %@…",
        siblingDoneFormat: "%@ quitada")
}
