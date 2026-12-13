// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Vorssaint

/// Labels for the personal build's keyboard section, which replaces Karabiner.
struct KeyRemapStrings {
    let title: String
    let caption: String
    let empty: String
    let add: String
    let remove: String
    let changesTo: String
    let fineSteps: String
    let fineStepsCaption: String
    let karabinerRunning: String
    let names: [UInt64: String]

    static func localized(_ language: AppLanguage) -> KeyRemapStrings {
        language == .es ? spanish : english
    }

    /// A key's name in the menus; a key with none shows its usage.
    func name(_ usage: UInt64) -> String {
        if let name = names[usage] { return name }
        let f13 = KeyRemapSupport.f13
        if usage >= f13, usage < f13 + 8 { return "F\(13 + usage - f13)" }
        return String(format: "0x%llX", usage)
    }

    private typealias Key = KeyRemapSupport

    static let english = KeyRemapStrings(
        title: "Keyboard",
        caption: "On every keyboard, as Karabiner-Elements did: while Vorssaint is open, keys change only as listed here, and macOS’s Modifier Keys setting is set aside. Quitting Vorssaint puts the keys back.",
        empty: "No key changes.",
        add: "Change a key",
        remove: "Remove",
        changesTo: "works as",
        fineSteps: "Option with brightness or volume: quarter steps",
        fineStepsCaption: "Also Option with F1, F2, F11 and F12.",
        karabinerRunning: "Karabiner-Elements is running and holds the keyboard. Quit it for these to take effect.",
        names: [
            Key.leftControl: "Left ⌃ Control", Key.leftOption: "Left ⌥ Option",
            Key.leftCommand: "Left ⌘ Command", Key.leftShift: "Left ⇧ Shift",
            Key.rightControl: "Right ⌃ Control", Key.rightOption: "Right ⌥ Option",
            Key.rightCommand: "Right ⌘ Command", Key.rightShift: "Right ⇧ Shift",
            Key.capsLock: "⇪ Caps Lock", Key.globe: "🌐 fn", Key.escape: "⎋ Escape", Key.tab: "⇥ Tab",
            Key.returnKey: "↩ Return", Key.delete: "⌫ Delete", Key.forwardDelete: "⌦ Forward Delete",
            Key.space: "Space",
        ])

    static let spanish = KeyRemapStrings(
        title: "Teclado",
        caption: "En todos los teclados, como hacía Karabiner-Elements: mientras Vorssaint está abierta, las teclas cambian solo como dice esta lista y se deja de lado el ajuste Teclas de modificación de macOS. Al salir de Vorssaint las teclas vuelven a ser las de siempre.",
        empty: "Ninguna tecla cambia.",
        add: "Cambiar una tecla",
        remove: "Quitar",
        changesTo: "funciona como",
        fineSteps: "Opción con brillo o volumen: cuartos de paso",
        fineStepsCaption: "También Opción con F1, F2, F11 y F12.",
        karabinerRunning: "Karabiner-Elements está abierto y tiene el teclado. Ciérralo para que esto haga efecto.",
        names: [
            Key.leftControl: "⌃ Control izquierdo", Key.leftOption: "⌥ Opción izquierda",
            Key.leftCommand: "⌘ Comando izquierdo", Key.leftShift: "⇧ Mayúsculas izquierda",
            Key.rightControl: "⌃ Control derecho", Key.rightOption: "⌥ Opción derecha",
            Key.rightCommand: "⌘ Comando derecho", Key.rightShift: "⇧ Mayúsculas derecha",
            Key.capsLock: "⇪ Bloq Mayús", Key.globe: "🌐 fn", Key.escape: "⎋ Esc", Key.tab: "⇥ Tabulador",
            Key.returnKey: "↩ Retorno", Key.delete: "⌫ Borrar", Key.forwardDelete: "⌦ Suprimir",
            Key.space: "Espacio",
        ])
}
