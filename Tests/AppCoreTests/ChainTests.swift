// SPDX-License-Identifier: GPL-3.0-or-later

import Model
import Recognizer
import TestSupport
import Testing
@testable import AppCore

func performChain(_ inputs: [Input], continues: @escaping @Sendable (Gesture) -> Bool) -> [GestureEvent] {
    let p = GesturePipeline()
    p.setWants({ _ in true }, continues: continues)
    return inputs.flatMap { input -> [GestureEvent] in
        switch input {
        case let .frame(f): p.process(device: 1, frame: f)
        case let .pressure(_, stage): p.pressure(stage)
        }
    }
}

@Suite struct ChainTests {
    static let turns: [(Gesture.Direction, Gesture.Direction)] = Gesture.Direction.allCases.flatMap { a in
        Gesture.Direction.allCases.filter { $0 != a }.map { (a, $0) }
    }

    @Test(arguments: Gesture.swipeFingers)
    func everyTurnIsASecondStep(_ n: Int) {
        for (a, b) in Self.turns {
            for seed in UInt64(1)...2 {
                let first = Gesture.swipe(fingers: n, direction: a)
                let events = performChain(Performance.chain(fingers: n, a, then: b, seed: seed), continues: { $0 == first })
                #expect(events == [GestureEvent(first), GestureEvent(.swipe(fingers: n, direction: b), after: first)],
                        "\(n) \(a) then \(b) seed \(seed): \(events.map { "\($0.gesture.id)<\($0.after?.id ?? "-")" })")
            }
        }
    }

    @Test(arguments: Gesture.swipeFingers)
    func withoutAChainBindingTheTouchEndsAfterTheFirstStep(_ n: Int) {
        for (a, b) in Self.turns {
            let events = performChain(Performance.chain(fingers: n, a, then: b), continues: { _ in false })
            #expect(events == [GestureEvent(.swipe(fingers: n, direction: a))])
        }
    }

    @Test func goingOnInTheSameDirectionIsNoSecondStep() {
        let first = Gesture.swipe(fingers: 4, direction: .right)
        let events = performChain(Performance.chain(fingers: 4, .right, then: .right), continues: { $0 == first })
        #expect(events == [GestureEvent(first)])
    }

    @Test(arguments: Gesture.holdFingers)
    func holdThenSwipe(_ n: Int) {
        let hold = Gesture.hold(fingers: n)
        let events = performChain(Performance.holdThenSwipe(fingers: n, direction: .left), continues: { $0 == hold })
        #expect(events == [GestureEvent(hold), GestureEvent(.swipe(fingers: n, direction: .left), after: hold)])
    }
}
