// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Vorssaint

/// What each Media tool does, in a line under its picker, and the words of
/// the simpler workspace around it.
struct MediaGuideStrings {
    let video: String
    let gif: String
    let image: String
    let text: String
    let dropTitle: String
    let dropHint: String
    let replaceHint: String
    let moreOptions: String
    let savedNextToOriginal: String
    let change: String

    static func localized(_ language: AppLanguage) -> MediaGuideStrings {
        language == .es ? spanish : english
    }

    static let english = MediaGuideStrings(
        video: "Makes a video smaller to send or keep. The original stays as it is.",
        gif: "Turns part of a video into an animated GIF.",
        image: "Compresses or converts images, one or many at once.",
        text: "Reads the text in an image so you can copy it.",
        dropTitle: "Drop a video or an image",
        dropHint: "Or click to choose one. The right tool opens by itself.",
        replaceHint: "Drop another file or click to change it",
        moreOptions: "More options",
        savedNextToOriginal: "Saved next to the original as",
        change: "Change…")

    static let spanish = MediaGuideStrings(
        video: "Reduce el tamaño de un vídeo para enviarlo o guardarlo. El original no se toca.",
        gif: "Convierte un fragmento de vídeo en un GIF animado.",
        image: "Comprime o convierte imágenes, una o varias a la vez.",
        text: "Lee el texto de una imagen para que puedas copiarlo.",
        dropTitle: "Suelta un vídeo o una imagen",
        dropHint: "O haz clic para elegirlo. Se abre la herramienta que toca.",
        replaceHint: "Suelta otro archivo o haz clic para cambiarlo",
        moreOptions: "Más opciones",
        savedNextToOriginal: "Se guarda junto al original como",
        change: "Cambiar…")
}
