// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Vorssaint

import AppKit
import Carbon.HIToolbox

/// The personal build zooms as LinearMouse's Zoom did: each wheel notch with
/// the zoom key presses Command-= or Command-− in the app in front. Browsers
/// answer with their page zoom and show its percentage, where a pinch only
/// magnified the page.
final class ScrollZoomKeys {
    #if VORSSAINT_PERSONAL
    static let isEnabled = true
    #else
    static let isEnabled = false
    #endif

    static let shared = ScrollZoomKeys()

    /// A trackpad or a free-spinning wheel reports points, not notches: this
    /// much distance makes one step.
    static let pointsPerStep: Double = 30
    /// A fast spin never fires more steps than this for one event.
    static let maximumStepsPerEvent = 3

    private let lock = NSLock()
    private var accumulated: Double = 0

    /// How many steps a wheel event makes, positive to zoom in.
    static func steps(delta: Double, continuous: Bool, accumulated: inout Double) -> Int {
        guard delta != 0 else { return 0 }
        guard continuous else {
            accumulated = 0
            return delta > 0 ? 1 : -1
        }
        // A change of direction starts over rather than paying back the rest.
        if accumulated != 0, (accumulated > 0) != (delta > 0) { accumulated = 0 }
        accumulated += delta
        let steps = Int(accumulated / pointsPerStep)
        accumulated -= Double(steps) * pointsPerStep
        return max(-maximumStepsPerEvent, min(maximumStepsPerEvent, steps))
    }

    /// Called from the scroll tap's thread.
    func receive(delta: Double, continuous: Bool) {
        let steps = lock.withLock { Self.steps(delta: delta, continuous: continuous, accumulated: &accumulated) }
        guard steps != 0 else { return }
        // The keyboard's layout is read on the main thread.
        DispatchQueue.main.async {
            for _ in 0..<abs(steps) { Self.press(zoomIn: steps > 0) }
        }
    }

    /// Command with the key this keyboard types = or − on, as a person would
    /// press it. The held ⌃ or ⌘ that asked for the zoom is replaced by
    /// Command alone, so the app sees its own zoom shortcut.
    private static func press(zoomIn: Bool) {
        let stroke = zoomIn
            ? MouseNavigationKeys.keyStroke(for: "=", command: true) ?? MouseNavigationKeys.keyStroke(for: "+", command: true)
            : MouseNavigationKeys.keyStroke(for: "-", command: true)
        let fallback: CGKeyCode = zoomIn ? CGKeyCode(kVK_ANSI_Equal) : CGKeyCode(kVK_ANSI_Minus)
        let keyCode = stroke?.keyCode ?? fallback
        let source = CGEventSource(stateID: .hidSystemState)
        guard let down = CGEvent(keyboardEventSource: source, virtualKey: keyCode, keyDown: true),
              let up = CGEvent(keyboardEventSource: source, virtualKey: keyCode, keyDown: false) else { return }
        let flags: CGEventFlags = stroke?.needsShift == true ? [.maskCommand, .maskShift] : .maskCommand
        down.flags = flags
        up.flags = flags
        down.post(tap: .cgSessionEventTap)
        up.post(tap: .cgSessionEventTap)
    }
}
