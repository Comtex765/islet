// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Vorssaint

import CoreGraphics
import Foundation

enum KeyRemapTests {
    static func run(_ suite: TestSuite) {
        typealias Support = KeyRemapSupport
        typealias Mapping = Support.Mapping
        typealias Rule = Support.Rule
        let swap = [Rule(from: Support.leftCommand, to: Support.leftControl),
                    Rule(from: Support.leftControl, to: Support.leftCommand)]
        let globe = Rule(from: Support.f13, to: Support.globe)
        let foreign = Mapping(source: 0x7_0000_0035, destination: 0x7_0000_0029)

        /// What a key ends up as: the system's table first, then this feature's.
        func pressed(_ key: UInt64, rules: [Rule], system: [Mapping] = []) -> UInt64 {
            let first = system.first { $0.source == key }?.destination ?? key
            return Support.mappings(for: rules, system: system).first { $0.source == first }?.destination ?? first
        }

        let fresh = Support.merged(existing: [], rules: swap + [globe])
        suite.expect(Support.sameTable(fresh, [Mapping(source: Support.leftCommand, destination: Support.leftControl),
                                              Mapping(source: Support.leftControl, destination: Support.leftCommand),
                                              Mapping(source: Support.f13, destination: Support.globe)]),
                     "each rule is one entry: Command and Control trade places and F13 becomes the globe key")
        let shared = Support.merged(existing: [foreign], rules: swap + [globe])
        suite.expect(shared.first == foreign && shared.count == 4,
                     "another tool's mapping for a key this feature does not list stays")
        suite.expect(Support.sameTable(Support.merged(existing: shared.reversed(), rules: swap + [globe]), shared),
                     "applying again gives the same table, in whatever order the system lists it")
        suite.expect(Support.cleared(shared) == [foreign]
                     && Support.merged(existing: shared, rules: []) == [foreign],
                     "no rules, or quitting, removes only this feature's entries")
        suite.expect(Support.merged(existing: fresh, rules: [globe]) == [Mapping(source: Support.f13, destination: Support.globe)],
                     "removing a rule takes its entry out")
        let oneWay = [Rule(from: Support.leftCommand, to: Support.leftControl)]
        suite.expect(pressed(Support.leftCommand, rules: oneWay) == Support.leftControl
                     && pressed(Support.leftControl, rules: oneWay) == Support.leftControl
                     && pressed(Support.rightCommand, rules: oneWay) == Support.rightCommand,
                     "a rule changes its key alone: the others keep their meaning")
        suite.expect(Support.keyMap([Rule(from: Support.capsLock, to: Support.escape),
                                     Rule(from: Support.capsLock, to: Support.tab)])[Support.capsLock] == Support.escape,
                     "the first rule for a key counts")
        let fn = Support.keyMap([Rule(from: Support.globe, to: Support.leftControl)])
        suite.expect(fn[Support.globe] == Support.leftControl && fn[Support.keyboardGlobe] == Support.leftControl,
                     "a rule for 🌐 covers both pages the key comes on")

        // This Mac's own Modifier Keys setting: Command and Control swapped on
        // both sides, with the entries it adds for Caps Lock and 🌐.
        let systemSwap = [Mapping(source: Support.capsLock, destination: Support.capsLock),
                          Mapping(source: Support.leftControl, destination: Support.leftCommand),
                          Mapping(source: Support.keyboardGlobe, destination: Support.globe),
                          Mapping(source: Support.rightControl, destination: Support.rightCommand),
                          Mapping(source: Support.globe, destination: Support.globe),
                          Mapping(source: Support.rightCommand, destination: Support.rightControl),
                          Mapping(source: Support.leftCommand, destination: Support.leftControl)]
        let keys = [Support.leftControl, Support.leftCommand, Support.rightControl, Support.rightCommand,
                    Support.capsLock, Support.globe, Support.keyboardGlobe, Support.f13, Support.escape]
        for rules in [[], swap, oneWay, swap + [globe], [Rule(from: Support.globe, to: Support.escape)]] {
            let wanted = Support.keyMap(rules)
            suite.expect(keys.allSatisfy { key in
                let expected = key == Support.keyboardGlobe && wanted[key] == nil ? Support.globe : (wanted[key] ?? key)
                return pressed(key, rules: rules, system: systemSwap) == expected
            }, "with Modifier Keys swapping both sides, every key does what the rules say and nothing else")
        }
        suite.expect(pressed(Support.rightCommand, rules: swap, system: systemSwap) == Support.rightCommand,
                     "right Command stays Command when only the left keys have rules")
        let capsToControl = [Mapping(source: Support.capsLock, destination: Support.leftControl)]
        suite.expect(pressed(Support.leftControl, rules: [], system: capsToControl) == Support.leftControl
                     && pressed(Support.leftControl, rules: swap, system: capsToControl) == Support.leftCommand,
                     "when Modifier Keys sends two keys to one, the key that is that one keeps its rule")

        let reported: [[String: Any]] = [["HIDKeyboardModifierMappingSrc": NSNumber(value: 30064771299 as UInt64),
                                          "HIDKeyboardModifierMappingDst": NSNumber(value: 30064771296 as UInt64)]]
        suite.expect(Support.mappings(from: reported) == [Mapping(source: Support.leftCommand, destination: Support.leftControl)]
                     && Support.mappings(from: nil).isEmpty,
                     "a table reads back as the system reports it, and a keyboard without one reads as empty")
        suite.expect(Support.mappings(from: Support.table(shared)) == shared, "a written table reads back unchanged")

        suite.expect(Support.isVirtualKeyboard(product: "Karabiner DriverKit VirtualHIDKeyboard 1.8.0")
                     && !Support.isVirtualKeyboard(product: "Apple Internal Keyboard / Trackpad")
                     && !Support.isVirtualKeyboard(product: nil),
                     "Karabiner's virtual keyboard is left alone so the swap is never applied twice")

        suite.expect(Support.decode(Support.encode(swap + [globe])) == swap + [globe]
                     && Support.decode("").isEmpty && Support.decode("zz>1,E3").isEmpty,
                     "rules are kept as text and read back; a broken pair is skipped")
        let name = "vorss.tests.keyremap"
        let defaults = UserDefaults(suiteName: name)!
        defaults.removePersistentDomain(forName: name)
        suite.expect(Support.rules(defaults) == swap + [globe], "with nothing kept, the rules are the setup Karabiner had")
        defaults.set(false, forKey: Support.legacySwapKey)
        Support.migrate(defaults)
        suite.expect(Support.rules(defaults) == [globe] && defaults.object(forKey: Support.legacySwapKey) == nil
                     && defaults.object(forKey: Support.legacyGlobeKey) == nil,
                     "the switches turn into rules once, as they were set, and are then forgotten")
        defaults.set("", forKey: Support.rulesKey)
        Support.migrate(defaults)
        suite.expect(Support.rules(defaults).isEmpty, "an emptied list stays empty")
        defaults.removePersistentDomain(forName: name)

        suite.expect(Support.mediaKey(functionKeyCode: 122) == .brightnessDown
                     && Support.mediaKey(functionKeyCode: 120) == .brightnessUp
                     && Support.mediaKey(functionKeyCode: 103) == .volumeDown
                     && Support.mediaKey(functionKeyCode: 111) == .volumeUp
                     && Support.mediaKey(functionKeyCode: 96) == nil,
                     "F1, F2, F11 and F12 are brightness and volume; F5 is not")
        let volumeDown = Int(Support.MediaKey.volumeDown.rawValue) << 16
        suite.expect(Support.auxiliaryPress(subtype: 8, data1: volumeDown | 0x0A00) == .init(key: .volumeDown, isDown: true)
                     && Support.auxiliaryPress(subtype: 8, data1: volumeDown | 0x0B00) == .init(key: .volumeDown, isDown: false)
                     && Support.auxiliaryPress(subtype: 8, data1: (7 << 16) | 0x0A00) == nil
                     && Support.auxiliaryPress(subtype: 7, data1: volumeDown | 0x0A00) == nil,
                     "only the brightness and volume keys' presses are read; mute and other events pass")
        suite.expect(Support.takesQuarterStep(.maskAlternate)
                     && !Support.takesQuarterStep([.maskAlternate, .maskShift])
                     && !Support.takesQuarterStep([.maskAlternate, .maskCommand])
                     && !Support.takesQuarterStep([]),
                     "Option alone becomes a quarter step; Option and Shift already is one")
    }
}
