// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Vorssaint

/// Label for the island row's way home.
struct NotchHomeStrings {
    let home: String
    var glassClarity = ""
    var glassClarityCaption = ""
    var glassDarker = ""
    var glassClearer = ""

    static func localized(_ language: AppLanguage) -> NotchHomeStrings {
        language == .es ? spanish : english
    }

    static let english = NotchHomeStrings(
        home: "Home",
        glassClarity: "Glass transparency",
        glassClarityCaption: "How much of what lies behind the open island shows through its glass. Less reads better over bright windows.",
        glassDarker: "Darker", glassClearer: "Clearer")
    static let spanish = NotchHomeStrings(
        home: "Inicio",
        glassClarity: "Transparencia del vidrio",
        glassClarityCaption: "Cuánto se ve lo que hay detrás de la isla abierta a través del vidrio. Con menos se lee mejor sobre ventanas claras.",
        glassDarker: "Más oscuro", glassClearer: "Más claro")
}
