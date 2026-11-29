// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Vorssaint

/// Labels for RAR extraction.
struct ArchiveExtractorStrings {
    let dropTitle: String
    let extractingFormat: String
    let doneFormat: String
    let failedFormat: String
    let encrypted: String

    static func localized(_ language: AppLanguage) -> ArchiveExtractorStrings {
        language == .es ? spanish : english
    }

    static let english = ArchiveExtractorStrings(
        dropTitle: "Extract",
        extractingFormat: "Extracting %@…",
        doneFormat: "Extracted %@",
        failedFormat: "Couldn’t extract %@: %@",
        encrypted: "it is password protected")

    static let spanish = ArchiveExtractorStrings(
        dropTitle: "Extraer",
        extractingFormat: "Extrayendo %@…",
        doneFormat: "Extraído: %@",
        failedFormat: "No se pudo extraer %@: %@",
        encrypted: "tiene contraseña")
}
