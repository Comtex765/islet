// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Vorssaint

/// Labels for turning trackpad scrolling around.
struct TrackpadInversionStrings {
    let title: String
    let caption: String

    static func localized(_ language: AppLanguage) -> TrackpadInversionStrings {
        language == .es ? spanish : english
    }

    static let english = TrackpadInversionStrings(
        title: "Invert trackpad scrolling",
        caption: "Content follows the classic direction while swipes between Spaces and full-screen apps keep natural scrolling.")

    static let spanish = TrackpadInversionStrings(
        title: "Invertir scroll del trackpad",
        caption: "El contenido va en sentido clásico y los gestos entre pantallas completas siguen con desplazamiento natural.")
}
