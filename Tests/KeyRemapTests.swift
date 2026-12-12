// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Vorssaint

import CoreGraphics
import Foundation

enum KeyRemapTests {
    static func run(_ suite: TestSuite) {
        typealias Support = KeyRemapSupport
        typealias Mapping = Support.Mapping
        let all = Support.Options(swapCommandControl: true, f13Globe: true, optionFineSteps: true)
        let foreign = Mapping(source: 0x7_0000_0039, destination: 0x7_0000_006D)

        let fresh = Support.merged(existing: [], options: all)
        suite.expect(fresh.contains(Mapping(source: Support.leftCommand, destination: Support.leftControl))
                     && fresh.contains(Mapping(source: Support.leftControl, destination: Support.leftCommand))
                     && fresh.contains(Mapping(source: Support.f13, destination: Support.globe))
                     && fresh.count == 3,
                     "Command and Control trade places and F13 becomes the globe key")
        let shared = Support.merged(existing: [foreign], options: all)
        suite.expect(shared.first == foreign && shared.count == 4,
                     "another tool's mapping on the same keyboard stays")
        suite.expect(Support.merged(existing: shared, options: all) == shared,
                     "applying again changes nothing, so nothing is written")
        suite.expect(Support.merged(existing: shared, options: .none) == [foreign],
                     "turning it off or quitting removes only this feature's entries")
        let globeOnly = Support.Options(swapCommandControl: false, f13Globe: true, optionFineSteps: false)
        suite.expect(Support.merged(existing: fresh, options: globeOnly) == [Mapping(source: Support.f13, destination: Support.globe)],
                     "turning the swap off takes both halves of it out")

        // The Mac's own Modifier Keys setting swapping both pairs, as this Mac's has it.
        let systemSwap = [Mapping(source: Support.leftControl, destination: Support.leftCommand),
                          Mapping(source: Support.leftCommand, destination: Support.leftControl),
                          Mapping(source: 0x7_0000_00E4, destination: 0x7_0000_00E7),
                          Mapping(source: 0x7_0000_00E7, destination: 0x7_0000_00E4)]
        let swapOff = Support.Options(swapCommandControl: false, f13Globe: false, optionFineSteps: false)
        let swapOn = Support.Options(swapCommandControl: true, f13Globe: false, optionFineSteps: false)
        func pressed(_ key: UInt64, system: [Mapping], options: Support.Options) -> UInt64 {
            let first = system.first { $0.source == key }?.destination ?? key
            return Support.mappings(for: options, system: system).first { $0.source == first }?.destination ?? first
        }
        suite.expect(pressed(Support.leftControl, system: systemSwap, options: swapOff) == Support.leftControl
                     && pressed(Support.leftCommand, system: systemSwap, options: swapOff) == Support.leftCommand,
                     "with the switch off, Control is Control even when Modifier Keys swaps it")
        suite.expect(pressed(Support.leftControl, system: systemSwap, options: swapOn) == Support.leftCommand
                     && pressed(Support.leftCommand, system: systemSwap, options: swapOn) == Support.leftControl
                     && Support.mappings(for: swapOn, system: systemSwap).isEmpty,
                     "with the switch on, Modifier Keys' swap is the one wanted and nothing is added on top")
        for system in [[], [Mapping(source: Support.leftCommand, destination: Support.leftCommand)]] {
            suite.expect(pressed(Support.leftControl, system: system, options: swapOn) == Support.leftCommand
                         && pressed(Support.leftControl, system: system, options: swapOff) == Support.leftControl
                         && Support.mappings(for: swapOff, system: system).isEmpty,
                         "without a swap in Modifier Keys the switch alone decides")
        }
        let controlToCaps = [Mapping(source: Support.leftControl, destination: 0x7_0000_0039)]
        suite.expect(Support.mappings(for: swapOn, system: controlToCaps) == Support.mappings(for: swapOn)
                     && Support.mappings(for: swapOff, system: controlToCaps).isEmpty,
                     "when Modifier Keys sends a key elsewhere the swap goes on top, as before")
        suite.expect(Support.cleared(Support.merged(existing: [foreign], options: swapOff, system: systemSwap)) == [foreign],
                     "quitting takes out the entries that undo Modifier Keys' swap too")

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

        let defaults = UserDefaults(suiteName: "vorss.tests.keyremap")!
        defaults.removePersistentDomain(forName: "vorss.tests.keyremap")
        suite.expect(Support.Options.read(defaults) == all, "every change is on until turned off")
        defaults.set(false, forKey: Support.f13GlobeKey)
        suite.expect(!Support.Options.read(defaults).f13Globe && Support.Options.read(defaults).mapsKeys,
                     "each change turns off on its own")
        defaults.removePersistentDomain(forName: "vorss.tests.keyremap")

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
