// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Vorssaint

import CoreGraphics
import Foundation

enum NotchGlassRunsTests {
    static func run(_ suite: TestSuite) {
        typealias Runs = NotchGlassRuns
        typealias Run = Runs.Run
        suite.expect(Runs.runs([]).isEmpty, "an empty row has no stretches")
        suite.expect(Runs.runs([true, true, true]) == [Run(range: 0..<3, buttons: true)],
                     "three buttons side by side share one capsule")
        let mixed = Runs.runs([false, true, true, false, true])
        suite.expect(mixed == [Run(range: 0..<1, buttons: false), Run(range: 1..<3, buttons: true),
                               Run(range: 3..<4, buttons: false), Run(range: 4..<5, buttons: true)],
                     "anything else in the row breaks the buttons into separate stretches")
        suite.expect(mixed.map(\.capsule) == [false, true, false, false],
                     "a button on its own keeps its round plate rather than a capsule")
        suite.expect(Runs.runs([false, false]) == [Run(range: 0..<2, buttons: false)],
                     "a row without buttons takes no glass")
        for count in 2...7 {
            suite.expect(Runs.capsuleWidth(buttons: count) <= CGFloat(count) * 34 - 6,
                         "a capsule of \(count) buttons fits where they fitted 6 points apart")
        }
    }
}
