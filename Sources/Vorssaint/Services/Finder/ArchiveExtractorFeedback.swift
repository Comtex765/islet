// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Vorssaint

import AppKit

extension ArchiveExtractor {
    /// Extracts with visible feedback: a HUD while working and when done, and
    /// the result selected in Finder.
    static func extractShowingResult(_ archives: [URL]) {
        let text = ArchiveExtractorStrings.localized(L10n.shared.language)
        for archive in archives where canExtract(archive) {
            QuickToolHUD.show(icon: "archivebox", message: String(format: text.extractingFormat,
                                                                   archive.lastPathComponent))
            extract(archive) { outcome in
                switch outcome {
                case let .extracted(result):
                    QuickToolHUD.show(icon: "checkmark.circle",
                                      message: String(format: text.doneFormat, result.lastPathComponent))
                    NSWorkspace.shared.activateFileViewerSelecting([result])
                case let .failed(reason):
                    QuickToolHUD.show(icon: "exclamationmark.triangle",
                                      message: String(format: text.failedFormat, archive.lastPathComponent, reason),
                                      showsFullMessage: true)
                }
            }
        }
    }
}
