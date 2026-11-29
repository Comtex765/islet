// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Vorssaint

/// Labels for taking features out of the personal build.
struct FeatureRemovalStrings {
    let remove: String
    let confirmTitleFormat: String
    let confirmMessage: String
    let removedTitle: String
    let removedCaption: String
    let restore: String

    static func localized(_ language: AppLanguage) -> FeatureRemovalStrings {
        language == .es ? spanish : english
    }

    static let english = FeatureRemovalStrings(
        remove: "Remove",
        confirmTitleFormat: "Remove %@?",
        confirmMessage: "It is uninstalled and disappears from Vorssaint: Settings, the island, the menus and search. You can bring it back under Removed.",
        removedTitle: "Removed",
        removedCaption: "Features taken out of this build. Restore one to see it here again and install it.",
        restore: "Restore")

    static let spanish = FeatureRemovalStrings(
        remove: "Quitar",
        confirmTitleFormat: "¿Quitar %@?",
        confirmMessage: "Se desinstala y desaparece de Vorssaint: Ajustes, la isla, los menús y la búsqueda. Puedes recuperarla en Quitadas.",
        removedTitle: "Quitadas",
        removedCaption: "Funciones sacadas de esta versión. Restaura una para que vuelva a aparecer aquí y poder instalarla.",
        restore: "Restaurar")
}
