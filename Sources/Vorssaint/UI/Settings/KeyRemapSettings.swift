// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Vorssaint

import SwiftUI

/// Personal build: the keyboard changes that replace Karabiner-Elements, at
/// the top of Shortcuts.
struct KeyRemapSettingsSection: View {
    @ObservedObject private var l10n = L10n.shared
    @AppStorage(KeyRemapSupport.swapCommandControlKey) private var swap = true
    @AppStorage(KeyRemapSupport.f13GlobeKey) private var globe = true
    @AppStorage(KeyRemapSupport.optionFineStepsKey) private var fineSteps = true
    @State private var karabinerRunning = false
    private var text: KeyRemapStrings { .localized(l10n.language) }

    var body: some View {
        Section {
            Toggle(text.swap, isOn: $swap)
            Toggle(text.globe, isOn: $globe)
            Toggle(isOn: $fineSteps) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(text.fineSteps)
                    Text(text.fineStepsCaption)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
            if karabinerRunning {
                Label(text.karabinerRunning, systemImage: "exclamationmark.triangle.fill")
                    .font(.caption)
                    .foregroundStyle(.orange)
            }
        } header: {
            Text(text.title)
        } footer: {
            Text(text.caption)
                .font(.caption)
                .foregroundStyle(.secondary)
        }
        .onChange(of: swap) { _, _ in KeyRemapService.shared.syncWithPreferences() }
        .onChange(of: globe) { _, _ in KeyRemapService.shared.syncWithPreferences() }
        .onChange(of: fineSteps) { _, _ in KeyRemapService.shared.syncWithPreferences() }
        .onAppear {
            karabinerRunning = KeyRemapService.karabinerIsRunning
            // Modifier Keys may have changed since; the tables are read again.
            KeyRemapService.shared.syncWithPreferences()
        }
    }
}
