// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Vorssaint

import AppKit
import CoreGraphics

/// What a modifier + right or middle click opens.
enum MouseModifierClickAction: String, CaseIterable, Identifiable {
    case none, apps, missionControl, appExpose

    var id: String { rawValue }

    init(storageValue: String?) {
        self = storageValue.flatMap(Self.init(rawValue:)) ?? .none
    }

    func title(_ language: AppLanguage) -> String {
        let spanish = language == .es
        switch self {
        case .none: return spanish ? "Nada" : "Nothing"
        case .apps: return spanish ? "Apps (Launchpad)" : "Apps (Launchpad)"
        case .missionControl: return "Mission Control"
        case .appExpose: return spanish ? "Ventanas de la app" : "Application windows"
        }
    }

    var symbol: String {
        switch self {
        case .none: return "nosign"
        case .apps: return "square.grid.3x3"
        case .missionControl: return "rectangle.3.group"
        case .appExpose: return "macwindow.on.rectangle"
        }
    }
}

/// Pure decisions for modifier clicks, kept apart from the event tap so they
/// can be tested without one.
enum MouseModifierClickSupport {
    /// CoreGraphics button numbers: 1 is the right button, 2 the middle one.
    static let rightButton: Int64 = 1
    static let middleButton: Int64 = 2

    struct Preferences: Equatable {
        var modifier: ScrollHorizontalModifier
        var right: MouseModifierClickAction
        var middle: MouseModifierClickAction

        var hasAction: Bool { right != .none || middle != .none }

        func action(for button: Int64) -> MouseModifierClickAction {
            switch button {
            case MouseModifierClickSupport.rightButton: return right
            case MouseModifierClickSupport.middleButton: return middle
            default: return .none
            }
        }
    }

    static func preferences(in defaults: UserDefaults = .standard) -> Preferences {
        Preferences(
            modifier: ScrollHorizontalModifier(rawValue:
                defaults.string(forKey: DefaultsKey.mouseModifierClickModifier) ?? "") ?? .command,
            right: MouseModifierClickAction(storageValue:
                defaults.string(forKey: DefaultsKey.mouseModifierClickRight)),
            middle: MouseModifierClickAction(storageValue:
                defaults.string(forKey: DefaultsKey.mouseModifierClickMiddle)))
    }

    static func isEnabled(in defaults: UserDefaults = .standard) -> Bool {
        AppFeature.mouseButtonShortcuts.isAvailable(in: defaults)
            && defaults.bool(forKey: DefaultsKey.mouseModifierClicksEnabled)
            && preferences(in: defaults).hasAction
    }

    /// The action a press asks for, or nil when the press must reach the app:
    /// the modifier has to be held alone, so ⌘⇧-click and friends stay theirs.
    static func action(button: Int64, flags: CGEventFlags,
                       preferences: Preferences) -> MouseModifierClickAction? {
        guard preferences.modifier.isHeldAlone(in: flags) else { return nil }
        let action = preferences.action(for: button)
        return action == .none ? nil : action
    }

    static func isButtonDown(_ type: CGEventType) -> Bool {
        type == .rightMouseDown || type == .otherMouseDown
    }

    static func isButtonUp(_ type: CGEventType) -> Bool {
        type == .rightMouseUp || type == .otherMouseUp
    }

    static func isButtonDrag(_ type: CGEventType) -> Bool {
        type == .rightMouseDragged || type == .otherMouseDragged
    }

    /// The system's Apps launcher (Launchpad before macOS 26).
    static func appsLauncherURL(fileManager: FileManager = .default) -> URL? {
        ["/System/Applications/Apps.app", "/System/Applications/Launchpad.app"]
            .map { URL(fileURLWithPath: $0) }
            .first { fileManager.fileExists(atPath: $0.path) }
    }

    static let missionControlURL = URL(fileURLWithPath: "/System/Applications/Mission Control.app")
}
