// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Vorssaint

/// Labels for the cleaner's System Data search.
struct CleanerSystemDataStrings {
    let section: String
    let optionTitle: String
    let optionCaption: String
    let appCachesTitle: String
    let appCachesCaption: String
    /// The apps that were open and kept their caches, by name.
    let skippedFormat: String
    let simulatorsTitle: String
    let simulatorsCaption: String
    let neverUsed: String
    let lastUsedFormat: String
    /// The simulators deleted with a system image, by name.
    let withSimulatorsFormat: String
    let orphanedSimulator: String

    static func localized(_ language: AppLanguage) -> CleanerSystemDataStrings {
        language == .es ? spanish : english
    }

    static let english = CleanerSystemDataStrings(
        section: "System Data",
        optionTitle: "System Data",
        optionCaption: "Also look through what macOS counts as System Data: caches apps keep outside Caches, the download caches of developer tools, and Xcode’s simulators.",
        appCachesTitle: "App caches",
        appCachesCaption: "What Chromium apps (Code, Claude, browsers) and tools such as uv or npm rebuild on their own. Only from what is closed.",
        skippedFormat: "Open now, left alone: %@. Quit them and scan again to clean theirs.",
        simulatorsTitle: "Xcode simulators",
        simulatorsCaption: "Systems Xcode downloaded for its simulators, with the simulators that run them. Deleted for good, not moved to the Trash; Xcode downloads them again when needed.",
        neverUsed: "Never used",
        lastUsedFormat: "Last used %@",
        withSimulatorsFormat: "with %@",
        orphanedSimulator: "Simulator whose system is gone")

    static let spanish = CleanerSystemDataStrings(
        section: "Datos del sistema",
        optionTitle: "Datos del sistema",
        optionCaption: "Busca también en lo que macOS cuenta como Datos del sistema: cachés que las apps guardan fuera de Cachés, cachés de descargas de herramientas de desarrollo y los simuladores de Xcode.",
        appCachesTitle: "Cachés de apps",
        appCachesCaption: "Lo que las apps hechas con Chromium (Code, Claude, navegadores) y herramientas como uv o npm vuelven a crear solas. Solo de lo que está cerrado.",
        skippedFormat: "Abiertas ahora, no se tocan: %@. Ciérralas y vuelve a buscar para limpiar las suyas.",
        simulatorsTitle: "Simuladores de Xcode",
        simulatorsCaption: "Sistemas que Xcode descargó para sus simuladores, con los simuladores que los usan. Se borran para siempre, no van a la Papelera; Xcode los vuelve a descargar si hacen falta.",
        neverUsed: "Sin usar",
        lastUsedFormat: "Último uso: %@",
        withSimulatorsFormat: "con %@",
        orphanedSimulator: "Simulador que se quedó sin su sistema")
}
