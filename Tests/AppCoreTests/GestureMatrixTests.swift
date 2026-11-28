// SPDX-License-Identifier: GPL-3.0-or-later

import Config
import Model
import Recognizer
import TestSupport
import Testing
@testable import AppCore

/// Drives a pipeline and the double-tap arbiter the way the engine does, from frames and pressure changes.
func perform(_ inputs: [Input], wants: @escaping @Sendable (Gesture) -> Bool = { _ in true }, sensitivity: Double = 0.5) -> [GestureEvent] {
    let p = GesturePipeline()
    p.setSensitivity(sensitivity)
    p.setWants(wants)
    let doubles = Set(Gesture.doubleTapFingers.filter { wants(.doubleTap(fingers: $0)) })
    var arbiter = TapArbiter<Void>()
    var out: [GestureEvent] = []
    for input in inputs {
        let events = switch input {
        case let .frame(f): p.process(device: 1, frame: f)
        case let .pressure(_, stage): p.pressure(stage)
        }
        out += arbiter.feed(events, context: (), at: input.time, wantsDoubleTap: doubles.contains).map(\.0)
    }
    return out + arbiter.flush(at: .infinity).map(\.0)
}

func matches(_ events: [GestureEvent], _ g: Gesture) -> Bool {
    g.isContinuous ? !events.isEmpty && events.allSatisfy { $0.gesture == g } : events == [GestureEvent(g)]
}

/// Every gesture the editor offers, performed synthetically with jitter, yields exactly that gesture and nothing
/// else, whether every gesture is bound or only this one.
@Suite struct GestureMatrixTests {
    static let sensitivities = [0.5, 0.65]

    @Test(arguments: GestureDraft.allGestures, sensitivities)
    func everyGestureWithEverythingBound(_ g: Gesture, sensitivity: Double) {
        for seed in UInt64(1)...3 {
            let events = perform(Performance.of(g, seed: seed), sensitivity: sensitivity)
            #expect(matches(events, g), "seed \(seed): \(events.map(\.gesture.id))")
        }
    }

    @Test(arguments: GestureDraft.allGestures, sensitivities)
    func everyGestureWithOnlyItselfBound(_ g: Gesture, sensitivity: Double) {
        for seed in UInt64(1)...3 {
            let events = perform(Performance.of(g, seed: seed), wants: { $0 == g }, sensitivity: sensitivity)
            #expect(matches(events, g), "seed \(seed): \(events.map(\.gesture.id))")
        }
    }

    /// Unbound gestures that would hold others back are not recognised at all.
    @Test(arguments: Gesture.holdFingers)
    func unboundHoldIsSilent(_ n: Int) {
        #expect(perform(Performance.of(.hold(fingers: n)), wants: { _ in false }).isEmpty)
    }

    /// Without a force swipe bound, a force click fires at the press, not at the release.
    @Test func forceClickIsImmediateWithoutForceSwipe() {
        let p = GesturePipeline()
        p.setWants { if case .forceSwipe = $0 { false } else { true } }
        var fired: Double?
        for input in Performance.of(.forceClick(fingers: 3)) {
            let events = switch input {
            case let .frame(f): p.process(device: 1, frame: f)
            case let .pressure(_, stage): p.pressure(stage)
            }
            if events.contains(GestureEvent(.forceClick(fingers: 3))) { fired = input.time }
        }
        #expect(fired == 0.25)
    }

    @Test func doubleTapUnboundIsTwoTaps() {
        let events = perform(Performance.of(.doubleTap(fingers: 3)), wants: { $0 != .doubleTap(fingers: 3) })
        #expect(events == [GestureEvent(.tap(fingers: 3)), GestureEvent(.tap(fingers: 3))])
    }
}

/// Modifier keys, places and app scopes, for every gesture.
@Suite struct ResolutionMatrixTests {
    static let allModifiers: [Modifiers] = (0..<16).map { Modifiers(rawValue: $0) }

    @Test(arguments: GestureDraft.allGestures)
    func mostSpecificBindingWins(_ g: Gesture) {
        for mods in Self.allModifiers {
            for place in Place.allCases where place != .anywhere {
                let anywhere = Binding(gesture: g, modifiers: mods, action: .nextWindow)
                let placed = Binding(gesture: g, modifiers: mods, place: place, action: .previousWindow)
                let app = Binding(gesture: g, modifiers: mods, apps: ["a.b"], action: .nextDisplay)
                let all = [anywhere, placed, app]
                func resolve(_ m: Modifiers, _ a: String?, _ p: Set<Place>) -> Binding.ID? {
                    BindingResolver.resolve(all, gesture: g, modifiers: m, app: a, places: p)?.id
                }
                #expect(resolve(mods, "x.y", [place]) == placed.id)
                #expect(resolve(mods, "a.b", [place]) == placed.id)
                #expect(resolve(mods, "a.b", []) == app.id)
                #expect(resolve(mods, "x.y", []) == anywhere.id)
                #expect(resolve(mods, nil, Set(Place.allCases).subtracting([place])) == anywhere.id)
                #expect(resolve(Modifiers(rawValue: (mods.rawValue + 1) % 16), "x.y", [place]) == nil)
            }
        }
    }
}
