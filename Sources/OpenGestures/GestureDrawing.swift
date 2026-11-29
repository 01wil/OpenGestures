// SPDX-License-Identifier: GPL-3.0-or-later

import Model
import SwiftUI

typealias TrackpadGesture = Model.Gesture

/// A small trackpad with finger dots that move the way the gesture goes. Drawn from the gesture value, so every
/// combination has one. With `live` touches it shows the user's real fingers instead.
struct GestureDrawing: View {
    var gesture: TrackpadGesture
    var after: TrackpadGesture?
    var live: [Touch]?
    var style: Style = .row
    var animate = true
    /// A fixed moment of the loop, for rendering frames to files.
    var time: Double?

    enum Style {
        case row, menu, stage

        var size: CGSize {
            switch self {
            case .row: Design.drawingRow
            case .menu: Design.drawingMenu
            case .stage: Design.drawingStage
            }
        }

        var radius: CGFloat { self == .stage ? Design.radiusLarge : Design.radiusSmall }
    }

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.colorScheme) private var scheme
    /// Rows rest while their window is in the background.
    @Environment(\.controlActiveState) private var active

    var body: some View {
        TimelineView(.animation(minimumInterval: style == .stage ? nil : 1 / 30, paused: !animate || reduceMotion || live != nil || active == .inactive)) { context in
            Canvas { gc, size in
                let still = !animate || reduceMotion
                let t = time ?? (still ? Choreography.keyMoment(gesture) : context.date.timeIntervalSinceReferenceDate)
                draw(in: &gc, size: size, time: t, still: still)
            }
        }
        .frame(width: style.size.width, height: style.size.height)
        .accessibilityHidden(true)
    }

    private func draw(in gc: inout GraphicsContext, size: CGSize, time: Double, still: Bool) {
        let inset: CGFloat = style == .stage ? 2 : 0.75
        let pad = CGRect(origin: .zero, size: size).insetBy(dx: inset, dy: inset)
        let shape = RoundedRectangle(cornerRadius: style.radius, style: .continuous).path(in: pad)
        gc.fill(shape, with: .style(.quaternary))
        gc.stroke(shape, with: .style(.tertiary), lineWidth: style == .stage ? 1 : 0.5)

        let finger = style == .stage ? 11.0 : style == .row ? 2.6 : 2.0
        // Fingers stay on the trackpad, whatever the choreography asks.
        let mx = (finger + 1) / pad.width, my = (finger + 1) / pad.height
        func point(_ p: CGPoint) -> CGPoint {
            CGPoint(x: pad.minX + min(max(p.x, mx), 1 - mx) * pad.width, y: pad.minY + min(max(p.y, my), 1 - my) * pad.height)
        }

        if let live {
            for touch in live where touch.isTouching || touch.state == 3 {
                let c = point(CGPoint(x: CGFloat(touch.x), y: 1 - CGFloat(touch.y)))
                let r = finger * (touch.isTouching ? 1 : 0.8) * CGFloat(min(max(touch.size, 0.6), 1.6))
                let dot = Path(ellipseIn: CGRect(x: c.x - r, y: c.y - r, width: 2 * r, height: 2 * r))
                if touch.isTouching { gc.fill(dot, with: .style(.primary)) } else { gc.stroke(dot, with: .style(.secondary), lineWidth: 1) }
            }
            return
        }

        let scene = Choreography.scene(gesture, after: after, at: time)
        for zone in scene.zones {
            let r = CGRect(x: pad.minX + zone.minX * pad.width, y: pad.minY + zone.minY * pad.height,
                           width: zone.width * pad.width, height: zone.height * pad.height)
            gc.fill(RoundedRectangle(cornerRadius: min(style.radius, r.width / 2), style: .continuous).path(in: r),
                    with: .style(.tint.opacity(0.22)))
        }
        for trail in scene.trails {
            var path = Path()
            path.move(to: point(trail.from))
            path.addLine(to: point(trail.to))
            gc.stroke(path, with: .style(.primary.opacity(0.18 * trail.opacity)), style: StrokeStyle(lineWidth: finger * 1.8, lineCap: .round))
        }
        for dot in scene.dots {
            let c = point(dot.at)
            let r = finger
            let circle = Path(ellipseIn: CGRect(x: c.x - r, y: c.y - r, width: 2 * r, height: 2 * r))
            if dot.touching {
                gc.fill(circle, with: .style(.primary.opacity(dot.opacity)))
            } else {
                gc.stroke(circle, with: .style(.primary.opacity(0.35 * dot.opacity)), lineWidth: style == .stage ? 1.5 : 0.75)
            }
            if dot.ring > 0 {
                let rr = r + dot.ring * r * 1.4
                gc.stroke(Path(ellipseIn: CGRect(x: c.x - rr, y: c.y - rr, width: 2 * rr, height: 2 * rr)),
                          with: .style(.primary.opacity(0.5 * (1 - dot.ring * 0.5) * dot.opacity)), lineWidth: style == .stage ? 2 : 0.8)
            }
            if dot.ripple > 0 {
                let rr = r + dot.ripple * r * 2.8
                gc.stroke(Path(ellipseIn: CGRect(x: c.x - rr, y: c.y - rr, width: 2 * rr, height: 2 * rr)),
                          with: .style(.primary.opacity(0.6 * (1 - dot.ripple))), lineWidth: style == .stage ? 1.5 : 0.6)
            }
        }
        if let progress = scene.holdProgress {
            let c = point(CGPoint(x: 0.5, y: 0.5))
            let r = style == .stage ? 56.0 : 11.0
            var arc = Path()
            arc.addArc(center: c, radius: r, startAngle: .degrees(-90), endAngle: .degrees(-90 + 360 * progress), clockwise: false)
            gc.stroke(arc, with: .style(.tint), style: StrokeStyle(lineWidth: style == .stage ? 3 : 1.2, lineCap: .round))
        }
    }
}

/// Pure: where the fingers are at a moment of the loop, in unit trackpad coordinates (origin top-left).
enum Choreography {
    struct Dot {
        var at: CGPoint
        var touching = true
        var opacity = 1.0
        /// 0...1, a press: a ring around the finger.
        var ring = 0.0
        /// 0...1, the moment a force click lands: a ring that grows and fades.
        var ripple = 0.0
    }

    struct Trail { var from: CGPoint; var to: CGPoint; var opacity = 1.0 }

    struct Scene {
        var dots: [Dot] = []
        var trails: [Trail] = []
        var zones: [CGRect] = []
        var holdProgress: Double?
    }

    static let loop = 2.2

    /// The still frame for Reduce Motion: the gesture at its most telling moment.
    static func keyMoment(_ g: TrackpadGesture) -> Double {
        switch g {
        case .forceClick, .cornerForceClick: 0.5 * loop
        case .tap, .cornerTap, .tipTap: 0.3 * loop
        default: 0.6 * loop
        }
    }

    static func scene(_ g: TrackpadGesture, after: TrackpadGesture?, at time: Double) -> Scene {
        guard let after else { return scene(g, phase: time.truncatingRemainder(dividingBy: loop) / loop) }
        // A chain plays its first step in the first half and continues, without lifting, in the second.
        let length = loop * 1.6
        let p = time.truncatingRemainder(dividingBy: length) / length
        let first = scene(after, phase: min(p * 2, 0.74), fadeOut: false)
        guard p >= 0.5 else { return first }
        let origin = first.dots.map(\.at)
        var second = scene(g, phase: 0.15 + (p - 0.5) * 2 * 0.85, from: origin)
        second.trails = first.trails.map { Trail(from: $0.from, to: $0.to, opacity: 0.6) } + second.trails
        return second
    }

    private static func ease(_ x: Double) -> Double { 1 - pow(1 - min(max(x, 0), 1), 3) }

    /// A row of `n` fingers around the centre, the first a little lower like a real hand.
    static func row(_ n: Int, spread: Double? = nil) -> [CGPoint] {
        let spread = spread ?? (n >= 4 ? 0.12 : 0.15)
        return (0..<n).map { i in
            CGPoint(x: 0.5 + (Double(i) - Double(n - 1) / 2) * spread, y: 0.5 + (i == 0 && n > 2 ? 0.1 : 0))
        }
    }

    static func vector(_ d: TrackpadGesture.Direction, _ length: Double) -> CGVector {
        switch d {
        case .left: CGVector(dx: -length, dy: 0)
        case .right: CGVector(dx: length, dy: 0)
        case .up: CGVector(dx: 0, dy: -length)
        case .down: CGVector(dx: 0, dy: length)
        }
    }

    static func cornerZone(_ c: TrackpadGesture.Corner, size: Double = 0.2) -> CGRect {
        let right = c == .topRight || c == .bottomRight, bottom = c == .bottomLeft || c == .bottomRight
        return CGRect(x: right ? 1 - size : 0, y: bottom ? 1 - size : 0, width: size, height: size)
    }

    private static func opacity(_ p: Double, fadeOut: Bool) -> Double {
        if p < 0.06 { return p / 0.06 }
        if fadeOut, p > 0.86 { return max(0, (1 - p) / 0.14) }
        return 1
    }

    static func scene(_ g: TrackpadGesture, phase p: Double, fadeOut: Bool = true, from origin: [CGPoint]? = nil) -> Scene {
        var s = Scene()
        let o = opacity(p, fadeOut: fadeOut)
        func swipe(_ n: Int, _ d: TrackpadGesture.Direction, start: Double = 0.15, pressed: Bool = false) {
            let v = vector(d, n >= 4 ? 0.2 : 0.3)
            let k = ease((p - start) / (0.75 - start))
            let base = origin ?? row(n).map { CGPoint(x: $0.x - v.dx / 2, y: $0.y - v.dy / 2) }
            for b in base {
                let end = CGPoint(x: b.x + v.dx * k, y: b.y + v.dy * k)
                s.trails.append(Trail(from: b, to: end, opacity: o))
                s.dots.append(Dot(at: end, opacity: o, ring: pressed ? 0.6 : 0))
            }
        }
        func blink(_ points: [CGPoint], _ windows: [ClosedRange<Double>]) {
            let down = windows.contains { $0.contains(p) }
            s.dots += points.map { Dot(at: $0, touching: down, opacity: down ? 1 : o) }
        }
        func press(_ points: [CGPoint], force: Bool) {
            let ring = p < 0.2 ? 0 : p < 0.45 ? (p - 0.2) / 0.25 : p < 0.7 ? 1 : max(0, 1 - (p - 0.7) / 0.1)
            let ripple = force && p > 0.45 && p < 0.62 ? (p - 0.45) / 0.17 : 0
            s.dots += points.map { Dot(at: $0, opacity: o, ring: force ? ring : min(ring, 0.5), ripple: ripple) }
        }
        switch g {
        case let .swipe(n, d): swipe(n, d)
        case let .tap(n): blink(row(n), [0.2...0.38])
        case let .doubleTap(n): blink(row(n), [0.15...0.28, 0.4...0.53])
        case let .hold(n):
            s.dots = row(n).map { Dot(at: $0, opacity: o) }
            s.holdProgress = min(max((p - 0.1) / 0.55, 0), 1)
        case let .click(n): press(row(n), force: false)
        case let .forceClick(n): press(row(n), force: true)
        case let .cornerForceClick(c):
            let z = cornerZone(c)
            s.zones = [z]
            press([CGPoint(x: z.midX, y: z.midY)], force: true)
        case let .forceSwipe(n, d):
            if p < 0.45 { press(row(n), force: true) } else { swipe(n, d, start: 0.45, pressed: true) }
        case let .pinch(n, d):
            let k = ease((p - 0.15) / 0.6)
            let r = d == .pinchIn ? 0.32 - 0.2 * k : 0.12 + 0.2 * k
            s.dots = (0..<n).map { i in
                let a = Double(i) / Double(n) * 2 * .pi + 0.6
                return Dot(at: CGPoint(x: 0.5 + r * cos(a) / 1.5, y: 0.5 + r * sin(a)), opacity: o)
            }
        case let .rotate(r):
            let a = 0.4 + (r == .clockwise ? 1 : -1) * ease((p - 0.15) / 0.6) * 1.2
            s.dots = [0, Double.pi].map { b in Dot(at: CGPoint(x: 0.5 + 0.22 * cos(a + b) / 1.5, y: 0.5 + 0.22 * sin(a + b)), opacity: o) }
        case let .tipTap(side, resting):
            // Resting fingers sit away from the side the tap lands on; a middle tap lands between two.
            let xs: [Double] = switch (resting, side) {
            case (1, .left): [0.6]
            case (1, _): [0.4]
            case (_, .left): [0.55, 0.7]
            case (_, .middle): [0.33, 0.67]
            case (_, .right): [0.3, 0.45]
            }
            s.dots = xs.map { Dot(at: CGPoint(x: $0, y: 0.55), opacity: o) }
            let tapX = switch side {
            case .left: xs[0] - 0.2
            case .middle: 0.5
            case .right: xs[xs.count - 1] + 0.2
            }
            blink([CGPoint(x: tapX, y: 0.47)], [0.4...0.55])
        case let .edgeSwipe(e):
            let k = ease((p - 0.15) / 0.6)
            let (from, v): (CGPoint, CGVector) = switch e {
            case .left: (CGPoint(x: 0.04, y: 0.5), CGVector(dx: 0.4, dy: 0))
            case .right: (CGPoint(x: 0.96, y: 0.5), CGVector(dx: -0.4, dy: 0))
            case .top: (CGPoint(x: 0.5, y: 0.06), CGVector(dx: 0, dy: 0.45))
            case .bottom: (CGPoint(x: 0.5, y: 0.94), CGVector(dx: 0, dy: -0.45))
            }
            let end = CGPoint(x: from.x + v.dx * k, y: from.y + v.dy * k)
            s.trails = [Trail(from: from, to: end, opacity: o)]
            s.dots = [Dot(at: end, opacity: o)]
        case let .edgeSlide(e):
            let k = sin(p * 2 * .pi) * 0.25
            let vertical = e == .left || e == .right
            let fixed = e == .left ? 0.05 : e == .right ? 0.95 : e == .top ? 0.08 : 0.92
            let at = vertical ? CGPoint(x: fixed, y: 0.5 - k) : CGPoint(x: 0.5 + k, y: fixed)
            s.trails = [vertical ? Trail(from: CGPoint(x: fixed, y: 0.25), to: CGPoint(x: fixed, y: 0.75))
                                 : Trail(from: CGPoint(x: 0.25, y: fixed), to: CGPoint(x: 0.75, y: fixed))]
            s.dots = [Dot(at: at)]
        case let .cornerTap(c):
            let z = cornerZone(c, size: 0.16)
            s.zones = [z]
            blink([CGPoint(x: z.midX, y: z.midY)], [0.2...0.38])
        }
        return s
    }
}

/// Where a gesture works, as a symbol beside its description.
extension Place {
    var symbol: String? {
        switch self {
        case .anywhere: nil
        case .titleBar: "macwindow"
        case .dock: "dock.rectangle"
        case .menuBar: "menubar.rectangle"
        case .fullScreen: "arrow.up.left.and.arrow.down.right"
        }
    }
}
