// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Vorssaint

import CoreGraphics
import Foundation

/// Personal build: the keyboard changes that used to take Karabiner-Elements.
/// Left Command and left Control trade places, and F13 acts as the 🌐 (fn)
/// key, on every keyboard through its own key mapping, so the whole system
/// sees the change and no driver is needed. Option with the brightness and
/// volume keys, or with F1, F2, F11 and F12, takes the system's quarter
/// steps instead of opening Settings.
enum KeyRemapSupport {
    #if VORSSAINT_PERSONAL
    static let isAvailable = true
    #else
    static let isAvailable = false
    #endif

    static let swapCommandControlKey = "keyRemapSwapCommandControl"
    static let f13GlobeKey = "keyRemapF13Globe"
    static let optionFineStepsKey = "keyRemapOptionFineSteps"

    struct Options: Equatable {
        var swapCommandControl = false
        var f13Globe = false
        var optionFineSteps = false

        static let none = Options()

        /// Each one is on until turned off: they replace a setup already in use.
        static func read(_ defaults: UserDefaults) -> Options {
            func value(_ key: String) -> Bool { defaults.object(forKey: key) as? Bool ?? true }
            return Options(swapCommandControl: value(swapCommandControlKey),
                           f13Globe: value(f13GlobeKey),
                           optionFineSteps: value(optionFineStepsKey))
        }

        var mapsKeys: Bool { swapCommandControl || f13Globe }
    }

    /// HID usages as key mapping tables take them: the page above the usage.
    static let leftControl: UInt64 = 0x7_0000_00E0
    static let leftCommand: UInt64 = 0x7_0000_00E3
    static let f13: UInt64 = 0x7_0000_0068
    /// The 🌐 (fn) key, on Apple's top-case page, as the system's own Modifier
    /// Keys setting writes it.
    static let globe: UInt64 = 0xFF_0000_0003

    struct Mapping: Equatable {
        let source: UInt64
        let destination: UInt64
    }

    /// The keys this feature remaps. Entries for them in a keyboard's table
    /// are its own and are replaced; every other entry belongs to someone else.
    static let ownedSources: Set<UInt64> = [leftControl, leftCommand, f13]

    /// The entries this feature writes. `system` is the table the system's own
    /// Modifier Keys setting gave the keyboard: when it already swaps left
    /// Command and Control, a second swap here would undo it, so the entries
    /// are worked out from where that table leaves each key. Left Command and
    /// Control then do what the switch says, whatever Modifier Keys does.
    static func mappings(for options: Options, system: [Mapping] = []) -> [Mapping] {
        var result: [Mapping] = []
        let systemTable = Dictionary(system.map { ($0.source, $0.destination) }) { _, last in last }
        let command = systemTable[leftCommand] ?? leftCommand
        let control = systemTable[leftControl] ?? leftControl
        if Set([command, control]) == [leftCommand, leftControl] {
            let swap = options.swapCommandControl
            for (arrives, wanted) in [(command, swap ? leftControl : leftCommand),
                                      (control, swap ? leftCommand : leftControl)] where arrives != wanted {
                result.append(Mapping(source: arrives, destination: wanted))
            }
        } else if options.swapCommandControl {
            // Modifier Keys sends one of them to another key; the swap goes on top.
            result.append(Mapping(source: leftCommand, destination: leftControl))
            result.append(Mapping(source: leftControl, destination: leftCommand))
        }
        if options.f13Globe { result.append(Mapping(source: f13, destination: globe)) }
        return result
    }

    /// A keyboard's table with this feature's entries brought up to date.
    static func merged(existing: [Mapping], options: Options, system: [Mapping] = []) -> [Mapping] {
        cleared(existing) + mappings(for: options, system: system)
    }

    /// A keyboard's table without this feature's entries: what quitting leaves.
    static func cleared(_ existing: [Mapping]) -> [Mapping] {
        existing.filter { !ownedSources.contains($0.source) }
    }

    /// Reads a table as the system reports it.
    static func mappings(from table: Any?) -> [Mapping] {
        guard let entries = table as? [[String: Any]] else { return [] }
        return entries.compactMap { entry in
            guard let source = (entry["HIDKeyboardModifierMappingSrc"] as? NSNumber)?.uint64Value,
                  let destination = (entry["HIDKeyboardModifierMappingDst"] as? NSNumber)?.uint64Value
            else { return nil }
            return Mapping(source: source, destination: destination)
        }
    }

    static func table(_ mappings: [Mapping]) -> [[String: Any]] {
        mappings.map {
            ["HIDKeyboardModifierMappingSrc": NSNumber(value: $0.source),
             "HIDKeyboardModifierMappingDst": NSNumber(value: $0.destination)]
        }
    }

    /// Karabiner's virtual keyboard sends what Karabiner already changed;
    /// mapping it again would undo the swap while Karabiner still runs.
    static func isVirtualKeyboard(product: String?) -> Bool {
        product?.localizedCaseInsensitiveContains("Karabiner") == true
    }

    // MARK: Quarter steps

    /// The brightness and volume keys as the system's auxiliary key events
    /// number them.
    enum MediaKey: Int32 {
        case volumeUp = 0
        case volumeDown = 1
        case brightnessUp = 2
        case brightnessDown = 3
    }

    /// F1, F2, F11 and F12 as plain function keys: an external keyboard's
    /// row, or the Mac's own with 🌐 held.
    static func mediaKey(functionKeyCode code: Int64) -> MediaKey? {
        switch code {
        case 122: return .brightnessDown
        case 120: return .brightnessUp
        case 103: return .volumeDown
        case 111: return .volumeUp
        default: return nil
        }
    }

    struct AuxiliaryPress: Equatable {
        let key: MediaKey
        let isDown: Bool
    }

    static func auxiliaryPress(subtype: Int, data1: Int) -> AuxiliaryPress? {
        guard subtype == 8 else { return nil }
        let state = (data1 >> 8) & 0xFF
        guard state == 0x0A || state == 0x0B,
              let key = MediaKey(rawValue: Int32((data1 >> 16) & 0xFFFF)) else { return nil }
        return AuxiliaryPress(key: key, isDown: state == 0x0A)
    }

    /// Option alone with a brightness or volume key opens its Settings pane;
    /// Option and Shift is the system's quarter step. Command and Control keep
    /// their own meanings.
    static func takesQuarterStep(_ flags: CGEventFlags) -> Bool {
        flags.contains(.maskAlternate) && flags.isDisjoint(with: [.maskShift, .maskCommand, .maskControl])
    }

    /// Marks the key presses this feature sends, so it lets them through.
    static let postedMarker: Int64 = 0x4B52_4D50
}
