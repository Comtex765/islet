// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Vorssaint

import SwiftUI

/// Chooses the pages offered under the island's player.
struct NotchMusicShortcutsCard: View {
    @ObservedObject private var l10n = L10n.shared
    @AppStorage(DefaultsKey.notchMusicShortcuts) private var stored =
        NotchMusicShortcutSupport.defaultDestinations.map(\.rawValue).joined(separator: ",")

    private var chosen: [NotchModule] {
        _ = stored
        return NotchMusicShortcutSupport.destinations()
    }

    var body: some View {
        let text = NotchMusicShortcutStrings.localized(l10n.language)
        SettingsCard(title: text.title) {
            Text(text.caption)
                .font(.caption)
                .foregroundStyle(.secondary)
            LazyVGrid(columns: [GridItem(.adaptive(minimum: 150), spacing: 8)], alignment: .leading, spacing: 8) {
                ForEach(NotchMusicShortcutSupport.choices.filter { $0.isAvailable() }, id: \.self) { module in
                    Toggle(isOn: binding(module)) {
                        Label(NotchMusicShortcutSupport.shortTitle(module, language: l10n.language),
                              systemImage: module.symbol)
                    }
                    .toggleStyle(.checkbox)
                    .disabled(!chosen.contains(module) && chosen.count >= NotchMusicShortcutSupport.maximumCount)
                }
            }
        }
    }

    private func binding(_ module: NotchModule) -> Binding<Bool> {
        Binding {
            chosen.contains(module)
        } set: { on in
            var next = chosen.filter { $0 != module }
            if on { next.append(module) }
            NotchMusicShortcutSupport.save(next)
            stored = UserDefaults.standard.string(forKey: DefaultsKey.notchMusicShortcuts) ?? ""
        }
    }
}
