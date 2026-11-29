// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Vorssaint

/// Label for the island row's way home.
struct NotchHomeStrings {
    let home: String

    static func localized(_ language: AppLanguage) -> NotchHomeStrings {
        language == .es ? spanish : english
    }

    static let english = NotchHomeStrings(home: "Home")
    static let spanish = NotchHomeStrings(home: "Inicio")
}
