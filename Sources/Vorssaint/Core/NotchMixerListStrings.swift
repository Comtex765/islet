// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Vorssaint

/// Labels for the personal island's mixer, which says which volume is which.
struct NotchMixerListStrings {
    let macTitle: String
    let macCaption: String
    let appsTitle: String
    let appsCaption: String
    let ownVolume: String
    let ownVolumeHelp: String

    static func localized(_ language: AppLanguage) -> NotchMixerListStrings {
        language == .es ? spanish : english
    }

    static let english = NotchMixerListStrings(
        macTitle: "Mac",
        macCaption: "The volume keys move the output",
        appsTitle: "Apps",
        appsCaption: "Each one on top of the Mac’s volume",
        ownVolume: "its own volume",
        ownVolumeHelp: "The same volume this app’s own slider shows")

    static let spanish = NotchMixerListStrings(
        macTitle: "Mac",
        macCaption: "Las teclas de volumen mueven la salida",
        appsTitle: "Apps",
        appsCaption: "Cada una sobre el volumen del Mac",
        ownVolume: "su propio volumen",
        ownVolumeHelp: "El mismo volumen que muestra el control de la app")
}
