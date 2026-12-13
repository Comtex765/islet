// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Vorssaint

import CoreGraphics
import Foundation

/// Personal build: the keyboard changes that used to take Karabiner-Elements.
/// Each rule turns one key into another, on every keyboard through its own key
/// mapping, so the whole system sees the change and no driver is needed. As
/// with Karabiner, while the rules apply the Mac's own Modifier Keys setting
/// is set aside: a key without a rule does what it says. Option with the
/// brightness and volume keys, or with F1, F2, F11 and F12, takes the
/// system's quarter steps instead of opening Settings.
enum KeyRemapSupport {
    #if VORSSAINT_PERSONAL
    static let isAvailable = true
    #else
    static let isAvailable = false
    #endif

    static let rulesKey = "keyRemapRules"
    static let optionFineStepsKey = "keyRemapOptionFineSteps"
    /// The two switches the rules replace, read once to write the first rules.
    static let legacySwapKey = "keyRemapSwapCommandControl"
    static let legacyGlobeKey = "keyRemapF13Globe"

    /// HID usages as key mapping tables take them: the page above the usage.
    static let leftControl: UInt64 = 0x7_0000_00E0
    static let leftShift: UInt64 = 0x7_0000_00E1
    static let leftOption: UInt64 = 0x7_0000_00E2
    static let leftCommand: UInt64 = 0x7_0000_00E3
    static let rightControl: UInt64 = 0x7_0000_00E4
    static let rightShift: UInt64 = 0x7_0000_00E5
    static let rightOption: UInt64 = 0x7_0000_00E6
    static let rightCommand: UInt64 = 0x7_0000_00E7
    static let capsLock: UInt64 = 0x7_0000_0039
    static let escape: UInt64 = 0x7_0000_0029
    static let tab: UInt64 = 0x7_0000_002B
    static let returnKey: UInt64 = 0x7_0000_0028
    static let delete: UInt64 = 0x7_0000_002A
    static let forwardDelete: UInt64 = 0x7_0000_004C
    static let space: UInt64 = 0x7_0000_002C
    static let f13: UInt64 = 0x7_0000_0068
    /// The 🌐 (fn) key, on Apple's top-case page, as the system's own Modifier
    /// Keys setting writes it.
    static let globe: UInt64 = 0xFF_0000_0003
    /// The same key as some keyboards send it, on Apple's keyboard page.
    static let keyboardGlobe: UInt64 = 0xFF01_0000_0003

    /// The keys a rule can name, in the order the menus list them. These are
    /// the keys this feature takes charge of: an entry for one of them in a
    /// keyboard's table is its own, and every other entry belongs to someone else.
    static let keys: [UInt64] = [leftControl, leftOption, leftCommand, leftShift,
                                 rightControl, rightOption, rightCommand, rightShift,
                                 capsLock, globe, escape, tab, returnKey, delete, forwardDelete, space]
        + (0..<8).map { f13 + UInt64($0) }

    struct Rule: Hashable {
        var from: UInt64
        var to: UInt64
    }

    struct Mapping: Hashable {
        let source: UInt64
        let destination: UInt64
    }

    // MARK: Rules

    /// Kept as `from>to` pairs of hex usages, comma separated; an empty text
    /// is no rules, and no text at all means the switches came first.
    static func encode(_ rules: [Rule]) -> String {
        rules.map { String($0.from, radix: 16, uppercase: true) + ">" + String($0.to, radix: 16, uppercase: true) }
            .joined(separator: ",")
    }

    static func decode(_ text: String) -> [Rule] {
        text.split(separator: ",").compactMap { pair in
            let parts = pair.split(separator: ">")
            guard parts.count == 2, let from = UInt64(parts[0], radix: 16), let to = UInt64(parts[1], radix: 16)
            else { return nil }
            return Rule(from: from, to: to)
        }
    }

    /// What the two switches did, as rules. Each was on until turned off.
    static func legacyRules(_ defaults: UserDefaults) -> [Rule] {
        var rules: [Rule] = []
        if defaults.object(forKey: legacySwapKey) as? Bool ?? true {
            rules += [Rule(from: leftCommand, to: leftControl), Rule(from: leftControl, to: leftCommand)]
        }
        if defaults.object(forKey: legacyGlobeKey) as? Bool ?? true {
            rules.append(Rule(from: f13, to: globe))
        }
        return rules
    }

    static func rules(_ defaults: UserDefaults) -> [Rule] {
        guard let text = defaults.string(forKey: rulesKey) else { return legacyRules(defaults) }
        return decode(text)
    }

    /// Writes the switches' rules the first time, so the list starts where they were.
    static func migrate(_ defaults: UserDefaults) {
        guard defaults.string(forKey: rulesKey) == nil else { return }
        defaults.set(encode(legacyRules(defaults)), forKey: rulesKey)
        defaults.removeObject(forKey: legacySwapKey)
        defaults.removeObject(forKey: legacyGlobeKey)
    }

    /// The first rule for a key counts. 🌐 stands for both of the pages it comes on.
    static func keyMap(_ rules: [Rule]) -> [UInt64: UInt64] {
        var result: [UInt64: UInt64] = [:]
        for rule in rules where result[rule.from] == nil {
            result[rule.from] = rule.to
            if rule.from == globe, result[keyboardGlobe] == nil { result[keyboardGlobe] = rule.to }
        }
        return result
    }

    // MARK: Key mapping

    /// The entries this feature writes. `system` is the table the Mac's own
    /// Modifier Keys setting gave the keyboard; the system reads it before
    /// this one, so each key is taken on from where that table leaves it, and
    /// in the end every key does what the rules say and nothing else. When
    /// that table sends two keys to one place they cannot be told apart, and
    /// the key that is that place keeps it.
    static func mappings(for rules: [Rule], system: [Mapping] = []) -> [Mapping] {
        let wanted = keyMap(rules)
        var systemTable: [UInt64: UInt64] = [:]
        for entry in system where systemTable[entry.source] == nil { systemTable[entry.source] = entry.destination }
        let involved = Set(wanted.keys).union(systemTable.keys).union(systemTable.values)
        var claims: [UInt64: (key: UInt64, wanted: UInt64)] = [:]
        for key in involved.sorted() {
            let arrives = systemTable[key] ?? key
            if let claim = claims[arrives], claim.key == arrives || key != arrives { continue }
            claims[arrives] = (key, wanted[key] ?? key)
        }
        return claims.filter { $0.key != $0.value.wanted }
            .map { Mapping(source: $0.key, destination: $0.value.wanted) }
            .sorted { $0.source < $1.source }
    }

    /// The keys whose entries are this feature's: every key it lists, and any
    /// key it writes an entry for.
    static func owned(_ mappings: [Mapping]) -> Set<UInt64> {
        Set(keys).union([keyboardGlobe]).union(mappings.map(\.source))
    }

    /// A keyboard's table with this feature's entries brought up to date.
    static func merged(existing: [Mapping], rules: [Rule], system: [Mapping] = []) -> [Mapping] {
        let entries = mappings(for: rules, system: system)
        let owned = owned(entries)
        return existing.filter { !owned.contains($0.source) } + entries
    }

    /// A keyboard's table without this feature's entries: what quitting leaves.
    static func cleared(_ existing: [Mapping]) -> [Mapping] {
        let owned = owned([])
        return existing.filter { !owned.contains($0.source) }
    }

    /// Two tables that hold the same entries, in whatever order the system lists them.
    static func sameTable(_ a: [Mapping], _ b: [Mapping]) -> Bool {
        Set(a) == Set(b) && a.count == b.count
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
