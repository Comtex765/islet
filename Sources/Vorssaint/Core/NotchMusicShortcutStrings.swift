// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Vorssaint

/// Labels for the island's shortcuts under the player.
struct NotchMusicShortcutStrings {
    let title: String
    let caption: String

    static func localized(_ language: AppLanguage) -> NotchMusicShortcutStrings {
        language == .es ? spanish : english
    }

    static let english = NotchMusicShortcutStrings(
        title: "Shortcuts under the player",
        caption: "Up to five pages, one click away from the island’s home.")

    static let spanish = NotchMusicShortcutStrings(
        title: "Accesos bajo el reproductor",
        caption: "Hasta cinco páginas, a un clic desde el inicio de la isla.")
}
