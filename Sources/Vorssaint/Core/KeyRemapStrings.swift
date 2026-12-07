// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Vorssaint

/// Labels for the personal build's keyboard section, which replaces Karabiner.
struct KeyRemapStrings {
    let title: String
    let caption: String
    let swap: String
    let globe: String
    let fineSteps: String
    let fineStepsCaption: String
    let karabinerRunning: String

    static func localized(_ language: AppLanguage) -> KeyRemapStrings {
        language == .es ? spanish : english
    }

    static let english = KeyRemapStrings(
        title: "Keyboard",
        caption: "On every keyboard, in place of Karabiner-Elements. Quitting Vorssaint puts the keys back.",
        swap: "Swap left ⌘ Command and ⌃ Control",
        globe: "F13 works as 🌐 fn",
        fineSteps: "Option with brightness or volume: quarter steps",
        fineStepsCaption: "Also Option with F1, F2, F11 and F12.",
        karabinerRunning: "Karabiner-Elements is running and holds the keyboard. Quit it for these to take effect.")

    static let spanish = KeyRemapStrings(
        title: "Teclado",
        caption: "En todos los teclados, en lugar de Karabiner-Elements. Al salir de Vorssaint las teclas vuelven a ser las de siempre.",
        swap: "Intercambiar ⌘ Comando y ⌃ Control izquierdos",
        globe: "F13 funciona como 🌐 fn",
        fineSteps: "Option con brillo o volumen: cuartos de paso",
        fineStepsCaption: "También Option con F1, F2, F11 y F12.",
        karabinerRunning: "Karabiner-Elements está abierto y tiene el teclado. Ciérralo para que esto haga efecto.")
}
