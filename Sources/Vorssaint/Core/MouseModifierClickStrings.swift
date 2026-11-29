// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Vorssaint

/// Labels for modifier + right or middle click actions.
struct MouseModifierClickStrings {
    let title: String
    let caption: String
    let keyLabel: String
    let rightClick: String
    let middleClick: String

    static func localized(_ language: AppLanguage) -> MouseModifierClickStrings {
        language == .es ? spanish : english
    }

    static let english = MouseModifierClickStrings(
        title: "Key + click",
        caption: "Hold a key and right or middle click to open Apps, Mission Control or the app’s windows.",
        keyLabel: "Key",
        rightClick: "Right click",
        middleClick: "Middle click")

    static let spanish = MouseModifierClickStrings(
        title: "Tecla + clic",
        caption: "Mantén una tecla y haz clic derecho o central para abrir Apps, Mission Control o las ventanas de la app.",
        keyLabel: "Tecla",
        rightClick: "Clic derecho",
        middleClick: "Clic central")
}
