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

@Suite struct TwoFingerTipTapTests {
    @Test(arguments: [(-0.2, Gesture.Side.left), (0.0, .middle), (0.2, .right)])
    func fires(dx: Double, side: Gesture.Side) {
        let frames = Synth.tipTap(taps: [(0.3, dx, 0.1)], resting: 2)
        #expect(recognize(frames) == [GestureEvent(.tipTap(side: side, resting: 2))])
    }

    @Test func repeatsWhileTheFingersRest() {
        let frames = Synth.tipTap(taps: [(0.3, 0.2, 0.1), (0.6, 0, 0.1), (0.9, -0.2, 0.1)], resting: 2)
        #expect(recognize(frames) == [.tipTap(side: .right, resting: 2), .tipTap(side: .middle, resting: 2), .tipTap(side: .left, resting: 2)]
            .map { GestureEvent($0) })
    }

    @Test func movingRestingFingersAreIgnored() {
        #expect(recognize(Synth.tipTap(taps: [(0.3, 0, 0.1)], resting: 2, restDrift: 0.2)).isEmpty)
    }

    @Test func threeFingersLandingTogetherAreATapNotATipTap() {
        let events = recognize(Synth.tap(fingers: 3, seed: 1))
        #expect(events == [GestureEvent(.tap(fingers: 3))])
    }

    @Test func idsRoundTrip() {
        for r in Gesture.tipTapResting {
            for s in GestureDraftSides.sides(r) {
                let g = Gesture.tipTap(side: s, resting: r)
                #expect(Gesture(id: g.id) == g)
            }
        }
        #expect(Gesture.tipTap(side: .left).id == "tiptap.left")
        #expect(Gesture.tipTap(side: .middle, resting: 2).id == "tiptap.2.middle")
        #expect(Gesture(id: "tiptap.middle") == nil)
        #expect(Gesture(id: "tiptap.1.middle") == nil)
    }
}

private enum GestureDraftSides {
    static func sides(_ resting: Int) -> [Gesture.Side] { resting == 2 ? Gesture.Side.allCases : [.left, .right] }
}
