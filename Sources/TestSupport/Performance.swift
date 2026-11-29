// SPDX-License-Identifier: GPL-3.0-or-later

import Model

/// One input to the recognisers: a touch frame, or the trackpad's pressure stage changing (0 released, 1 click,
/// 2 force click), as the app receives them.
public enum Input: Sendable {
    case frame(TouchFrame)
    case pressure(at: Double, stage: Int)

    public var time: Double {
        switch self {
        case let .frame(f): f.timestamp
        case let .pressure(t, _): t
        }
    }
}

/// A synthetic, deterministic performance of any gesture, for tests that cover every gesture.
public enum Performance {
    /// Frames and pressure changes in time order; at the same instant the frame comes first.
    public static func merge(_ frames: [TouchFrame], pressure: [(at: Double, stage: Int)] = []) -> [Input] {
        let all = frames.map(Input.frame) + pressure.map { Input.pressure(at: $0.at, stage: $0.stage) }
        return all.enumerated().sorted { a, b in
            a.element.time != b.element.time ? a.element.time < b.element.time : a.offset < b.offset
        }.map(\.element)
    }

    /// A click (stage 1) pressed at `at` and released `hold` later.
    public static func click(at: Double = 0.12, hold: Double = 0.1) -> [(at: Double, stage: Int)] {
        [(at, 1), (at + hold, 0)]
    }

    /// A press that reaches the force stage at `at + 0.13` and is released at `release`.
    public static func force(at: Double = 0.12, release: Double = 0.45) -> [(at: Double, stage: Int)] {
        [(at, 1), (at + 0.13, 2), (release - 0.05, 1), (release, 0)]
    }

    public static func of(_ gesture: Gesture, seed: UInt64 = 1) -> [Input] {
        switch gesture {
        case let .swipe(n, d):
            return merge(Synth.swipe(fingers: n, direction: d, seed: seed))
        case let .tap(n):
            return merge(Synth.tap(fingers: n, seed: seed))
        case let .doubleTap(n):
            return merge(Synth.tap(fingers: n, seed: seed).then(Synth.tap(fingers: n, seed: seed + 1), gap: 0.15))
        case let .hold(n):
            return merge(Synth.tap(fingers: n, duration: 0.8, seed: seed))
        case let .click(n):
            return merge(Synth.tap(fingers: n, duration: 0.35, seed: seed), pressure: click())
        case let .forceClick(n):
            return merge(Synth.tap(fingers: n, duration: 0.6, seed: seed), pressure: force())
        case let .cornerForceClick(c):
            return merge(Synth.tap(fingers: 1, duration: 0.6, at: [Synth.corner(c, inset: 0.08)], seed: seed), pressure: force())
        case let .forceSwipe(n, d):
            let fingers = Synth.row(n).enumerated().map { i, p in
                Synth.Finger(id: i + 1, down: Double(i) * 0.005, up: 0.6,
                             path: Synth.linear(from: p, by: Synth.vector(d, 0.15), start: 0.3, duration: 0.15))
            }
            return merge(Synth.render(fingers, seed: seed), pressure: force(release: 0.55))
        case let .pinch(n, d):
            return merge(Synth.spread(fingers: n, scale: d == .pinchIn ? 0.6 : 1.6, seed: seed))
        case let .rotate(r):
            return merge(Synth.spread(fingers: 2, turn: r == .clockwise ? -0.6 : 0.6, seed: seed))
        case let .tipTap(s, r):
            let reach = r == 1 ? 0.12 : 0.2
            return merge(Synth.tipTap(taps: [(0.3, s == .left ? -reach : s == .right ? reach : 0, 0.1)], resting: r, seed: seed))
        case let .edgeSwipe(e):
            return merge(Synth.stroke(e, inward: 0.25, seed: seed))
        case let .edgeSlide(e):
            return merge(Synth.stroke(e, along: 0.2, seed: seed))
        case let .cornerTap(c):
            return merge(Synth.tap(fingers: 1, at: [Synth.corner(c)], seed: seed))
        }
    }
}

extension Synth {
    /// One finger rests at the centre, or two either side of it; each tap is (land time, x offset from the centre,
    /// held for).
    public static func tipTap(taps: [(at: Double, dx: Double, hold: Double)], resting: Int = 1, restDrift: Double = 0,
                              seed: UInt64 = 1) -> [TouchFrame] {
        let end = (taps.map { $0.at + $0.hold }.max() ?? 0) + 0.2
        let xs = resting == 1 ? [0.5] : [0.42, 0.58]
        let rest = xs.enumerated().map { i, x in
            Finger(id: i + 1, down: Double(i) * 0.01, up: end, path: linear(from: (x, 0.4), by: (restDrift, 0), start: 0, duration: end))
        }
        let tappers = taps.enumerated().map { i, tap in
            Finger(id: i + 1 + resting, down: tap.at, up: tap.at + tap.hold, path: { _ in (0.5 + tap.dx, 0.42) })
        }
        return render(rest + tappers, seed: seed)
    }

    /// One finger starting `inset` from the middle of `edge`, moving `inward` towards the centre and `along` the edge
    /// (up for left/right, right for top/bottom).
    public static func stroke(_ edge: Gesture.Edge, inset: Double = 0.02, inward: Double = 0, along: Double = 0, seed: UInt64 = 1) -> [TouchFrame] {
        let (start, move): ((x: Double, y: Double), (x: Double, y: Double)) = switch edge {
        case .left: ((inset, 0.5), (inward, along))
        case .right: ((1 - inset, 0.5), (-inward, along))
        case .bottom: ((0.5, inset), (along, inward))
        case .top: ((0.5, 1 - inset), (along, -inward))
        }
        return render([Finger(id: 1, down: 0, up: 0.35, path: linear(from: start, by: move, start: 0.05, duration: 0.25))], seed: seed)
    }
}

extension Performance {
    /// A swipe that turns without lifting: `first` for 0.15, then `then` for 0.15, starting from a row of fingers.
    public static func chain(fingers n: Int, _ first: Gesture.Direction, then second: Gesture.Direction,
                             holdFirst: Double = 0, seed: UInt64 = 1) -> [Input] {
        let a = Synth.vector(first, 0.18), b = Synth.vector(second, 0.18)
        let start = 0.08 + holdFirst
        let fingers = Synth.row(n).enumerated().map { i, p in
            Synth.Finger(id: i + 1, down: Double(i) * 0.01, up: start + 0.5) { t in
                let k1 = min(max((t - start) / 0.15, 0), 1), k2 = min(max((t - start - 0.2) / 0.15, 0), 1)
                return (p.x + a.x * k1 + b.x * k2, p.y + a.y * k1 + b.y * k2)
            }
        }
        return merge(Synth.render(fingers, seed: seed))
    }

    /// Fingers rest for `rest`, then swipe.
    public static func holdThenSwipe(fingers n: Int, rest: Double = 0.7, direction: Gesture.Direction, seed: UInt64 = 1) -> [Input] {
        let fingers = Synth.row(n).enumerated().map { i, p in
            Synth.Finger(id: i + 1, down: Double(i) * 0.01, up: rest + 0.35,
                         path: Synth.linear(from: p, by: Synth.vector(direction, 0.25), start: rest, duration: 0.2))
        }
        return merge(Synth.render(fingers, seed: seed))
    }
}
