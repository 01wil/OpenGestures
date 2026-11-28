// SPDX-License-Identifier: GPL-3.0-or-later

import Model
import TestSupport
import Testing
@testable import Recognizer

@Suite struct TipTapTests {
    static func frames(taps: [(at: Double, dx: Double, hold: Double)], restDrift: Double = 0) -> [TouchFrame] {
        Synth.tipTap(taps: taps, restDrift: restDrift)
    }

    @Test(arguments: [(-0.12, Gesture.Side.left), (0.12, .right)])
    func fires(dx: Double, side: Gesture.Side) {
        #expect(recognize(Self.frames(taps: [(0.3, dx, 0.1)])) == [GestureEvent(.tipTap(side: side))])
    }

    @Test func repeatsWhileTheFingerRests() {
        let events = recognize(Self.frames(taps: [(0.3, 0.12, 0.1), (0.6, -0.12, 0.1)]))
        #expect(events == [GestureEvent(.tipTap(side: .right)), GestureEvent(.tipTap(side: .left))])
    }

    @Test func restTooShortIsIgnored() {
        #expect(recognize(Self.frames(taps: [(0.06, 0.12, 0.1)])).isEmpty)
    }

    @Test func tapHeldTooLongIsIgnored() {
        #expect(recognize(Self.frames(taps: [(0.3, 0.12, 0.5)])).isEmpty)
    }

    @Test func movingRestFingerIsIgnored() {
        #expect(recognize(Self.frames(taps: [(0.3, 0.12, 0.1)], restDrift: 0.2)).isEmpty)
    }
}
