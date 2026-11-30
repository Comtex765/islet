// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Vorssaint

import AppKit
import SwiftUI

/// The one question a quick uninstall asks: a large card with the app's icon,
/// above every Vorssaint surface (the island included), centered on the
/// screen with the pointer. Return confirms, Escape cancels.
enum QuickUninstallConfirmation {
    struct Choice {
        let confirmed: Bool
        let includePossible: Bool
    }

    /// The panel on screen, kept alive until it answers.
    private static var current: NSPanel?

    /// Shows the card and calls `completion` once, with the answer. Not
    /// modal: the rest of the app keeps running, and the card's buttons, Return
    /// and Escape answer it.
    static func ask(name: String, icon: NSImage, summary: String, note: String?,
                    possibleTitle: String?, completion: @escaping (Choice) -> Void) {
        current?.close()
        let model = Model()
        let text = QuickUninstallStrings.localized(L10n.shared.language)
        var panel: Panel!
        var answered = false
        let answer: (Bool) -> Void = { confirmed in
            guard !answered else { return }
            answered = true
            panel.orderOut(nil)
            current = nil
            completion(Choice(confirmed: confirmed, includePossible: model.includePossible))
        }
        let view = Card(model: model, name: String(format: text.titleFormat, name), icon: icon,
                        summary: summary, note: note, possibleTitle: possibleTitle,
                        removeTitle: text.remove, cancelTitle: L10n.shared.s.uninstallerCancel,
                        onAnswer: answer)
        let host = NSHostingView(rootView: view)
        host.layoutSubtreeIfNeeded()
        let size = host.fittingSize
        panel = Panel(contentRect: NSRect(origin: .zero, size: size),
                      styleMask: [.borderless], backing: .buffered, defer: false)
        panel.onCancel = { answer(false) }
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.hasShadow = true
        panel.isReleasedWhenClosed = false
        // Above the island (status bar + 1) and its own child windows.
        panel.level = NSWindow.Level(rawValue: NSWindow.Level.popUpMenu.rawValue + 1)
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
        panel.contentView = host
        let screen = NSScreen.screens.first { $0.frame.contains(NSEvent.mouseLocation) } ?? NSScreen.main
        if let visible = screen?.visibleFrame {
            panel.setFrameOrigin(NSPoint(x: visible.midX - size.width / 2,
                                         y: visible.midY - size.height / 2 + visible.height * 0.08))
        }
        current = panel
        NSApp.activate(ignoringOtherApps: true)
        panel.makeKeyAndOrderFront(nil)
    }

    private final class Panel: NSPanel {
        var onCancel: (() -> Void)?
        override var canBecomeKey: Bool { true }
        override var canBecomeMain: Bool { true }
        override func cancelOperation(_ sender: Any?) { onCancel?() }
    }

    private final class Model: ObservableObject {
        @Published var includePossible = false
    }

    private struct Card: View {
        @ObservedObject var model: Model
        let name: String
        let icon: NSImage
        let summary: String
        let note: String?
        let possibleTitle: String?
        let removeTitle: String
        let cancelTitle: String
        let onAnswer: (Bool) -> Void

        var body: some View {
            VStack(spacing: 14) {
                ZStack(alignment: .bottomTrailing) {
                    Image(nsImage: icon)
                        .resizable()
                        .interpolation(.high)
                        .frame(width: 112, height: 112)
                    Image(systemName: "trash.circle.fill")
                        .symbolRenderingMode(.palette)
                        .foregroundStyle(.white, .red)
                        .font(.system(size: 34))
                        .offset(x: 6, y: 6)
                }
                .padding(.top, 6)
                Text(name)
                    .font(.system(size: 20, weight: .semibold))
                    .multilineTextAlignment(.center)
                Text(summary)
                    .font(.system(size: 13))
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
                if let note {
                    Label(note, systemImage: "shippingbox")
                        .font(.system(size: 12))
                        .foregroundStyle(.secondary)
                }
                if let possibleTitle {
                    Toggle(possibleTitle, isOn: $model.includePossible)
                        .toggleStyle(.checkbox)
                        .font(.system(size: 12))
                        .foregroundStyle(.secondary)
                }
                VStack(spacing: 8) {
                    Button(role: .destructive) {
                        onAnswer(true)
                    } label: {
                        Label(removeTitle, systemImage: "trash")
                            .frame(maxWidth: .infinity)
                    }
                    .modifier(GlassButton(prominent: true))
                    .tint(.red)
                    .controlSize(.extraLarge)
                    .keyboardShortcut(.defaultAction)
                    Button {
                        onAnswer(false)
                    } label: {
                        Text(cancelTitle).frame(maxWidth: .infinity)
                    }
                    .modifier(GlassButton(prominent: false))
                    .controlSize(.extraLarge)
                    .keyboardShortcut(.cancelAction)
                }
                .padding(.top, 6)
            }
            .padding(26)
            .frame(width: 340)
            .modifier(GlassCard())
        }
    }
}

/// Native Liquid Glass on macOS 26, the regular material before it.
private struct GlassCard: ViewModifier {
    func body(content: Content) -> some View {
        let shape = RoundedRectangle(cornerRadius: 28, style: .continuous)
#if compiler(>=6.2)
        if #available(macOS 26, *) {
            content.glassEffect(.regular, in: shape)
        } else {
            content.background(.regularMaterial, in: shape)
        }
#else
        content.background(.regularMaterial, in: shape)
#endif
    }
}

private struct GlassButton: ViewModifier {
    let prominent: Bool

    func body(content: Content) -> some View {
#if compiler(>=6.2)
        if #available(macOS 26, *) {
            if prominent { content.buttonStyle(.glassProminent) } else { content.buttonStyle(.glass) }
        } else {
            if prominent { content.buttonStyle(.borderedProminent) } else { content.buttonStyle(.bordered) }
        }
#else
        if prominent { content.buttonStyle(.borderedProminent) } else { content.buttonStyle(.bordered) }
#endif
    }
}
