// SPDX-License-Identifier: GPL-3.0-or-later

import Foundation
import Model

/// Turns a stream of `TouchFrame`s into `GestureEvent`s. Not thread-safe; feed it from one queue.
public final class GestureRecognizer {
    public var tuning: Tuning
    /// Whether a gesture is bound. Gestures that would otherwise hold others back (hold, force swipe) are only
    /// recognised when wanted, so an unbound hold never swallows the swipe that follows it.
    public var wants: (Gesture) -> Bool = { _ in true }
    /// Whether some binding continues after this gesture ("and then"). If so, the touch stays open for a next step.
    public var continues: (Gesture) -> Bool = { _ in false }
    private static let maxMissingFrames = 2
    /// Real fingers show up in a hover state for two frames or more before they touch (all 161 recorded contacts);
    /// a contact seen in fewer frames is noise and must not raise the finger count.
    private static let minFramesSeen = 3
    /// A session survives this long without a touching contact: a light touch can drop out of the touching
    /// state, or out of the frame entirely, for a frame.
    private static let liftGrace = 0.03

    private struct Track {
        var start: Point
        var down: Double
        var travel = 0.0
    }

    /// From the first finger down until all fingers are lifted.
    private struct Session {
        var start: Double
        var last: Double
        var maxCount = 0
        /// A discrete gesture fired; nothing else fires until all fingers lift.
        var done = false
        /// Every finger seen in this session, including lifted ones.
        var tracks: [Int: Track] = [:]
        /// Finger positions when the set of fingers last changed; movement is measured from here
        /// so a finger landing or lifting does not look like a jump of the centroid.
        var baseline: [Int: Point] = [:]
        var history: [(t: Double, offset: Point)] = []
        /// A finger landed next to one or two resting ones.
        var tip: (rest: [Int], tapper: Int, landed: Double)?
        var tipTaps = 0
        /// The edge a one-finger slide runs along, and how far along it has been reported so far.
        var slide: (edge: Gesture.Edge, reported: Double)?
        /// When the number of fingers last changed; a hold counts from here.
        var countSince: Double
        /// The trackpad was pressed down (a physical click) during this session.
        var pressed = false
        /// Fingers down when the trackpad was pressed, and the highest pressure stage reached.
        var pressFingers = 0
        var maxStage = 0
        /// The last step of a chain that is still open for a next step.
        var chain: Gesture?
    }

    /// A force click waiting to see whether a force swipe follows, because one is bound.
    private struct PendingForce {
        var gesture: Gesture
        var fingers: Int
        var start: [Int: Point]
    }

    private var positions: [Int: Point] = [:]
    private var palms: Set<Int> = []
    /// Consecutive frames each finger has been absent while others stayed down.
    private var missing: [Int: Int] = [:]
    private var session: Session?
    /// Frames each contact in the last frame has been seen in, in any state.
    private var seen: [Int: Int] = [:]
    /// The last session that ended, resumed if fingers come back within `liftGrace`.
    private var ended: (session: Session, at: Double)?
    /// The last tap, for telling a double tap.
    private var lastTap: (fingers: Int, end: Double)?
    private var stage = 0
    private var pendingForce: PendingForce?
    /// A press whose fingers lifted before macOS reported the release; the click still fires on release.
    private var releasedAfterLift: (fingers: Int, maxStage: Int)?

    public init(tuning: Tuning = .init()) {
        self.tuning = tuning
    }

    /// Fingers on the trackpad now, palms and unconfirmed contacts not counted.
    public var fingersDown: Int { positions.count }

    public func reset() {
        positions = [:]
        palms = []
        missing = [:]
        session = nil
        seen = [:]
        ended = nil
        lastTap = nil
        stage = 0
        pendingForce = nil
        releasedAfterLift = nil
    }

    public func process(_ frame: TouchFrame) -> [GestureEvent] {
        let t = frame.timestamp
        // A tracked finger that drops out for a frame keeps its count.
        seen = Dictionary(frame.touches.map { ($0.id, (seen[$0.id] ?? 0) + 1) }, uniquingKeysWith: max)
            .merging(seen.filter { positions[$0.key] != nil }) { new, _ in new }
        if let s = session, t - s.last < Self.liftGrace, !frame.touches.isEmpty, !frame.touches.contains(where: \.isTouching) {
            return []
        }
        let contacts = frame.touches.filter { $0.isTouching && seen[$0.id]! >= Self.minFramesSeen }
        // A contact that was ever palm-sized stays ignored for its lifetime. A palm touches at fingertip size and
        // grows, so a finger that turns into a palm voids its session.
        let big = Set(contacts.filter { $0.size > tuning.palmSize }.map(\.id))
        if session?.tracks.keys.contains(where: { big.contains($0) && !palms.contains($0) }) == true { session?.done = true }
        palms = palms.intersection(contacts.map(\.id)).union(big)
        var current = Dictionary(
            contacts.filter { !palms.contains($0.id) }.map { ($0.id, Point(x: Double($0.x), y: Double($0.y))) },
            uniquingKeysWith: { a, _ in a })
        // A finger that drops out for a frame or two is still there, at its last position.
        if current.isEmpty { missing = [:] } else {
            let seen = current
            missing = missing.filter { seen[$0.key] == nil }
            for (id, p) in positions where seen[id] == nil {
                let n = (missing[id] ?? 0) + 1
                if n <= Self.maxMissingFrames { missing[id] = n; current[id] = p } else { missing[id] = nil }
            }
        }
        let landed = Set(current.keys).subtracting(positions.keys)
        let setChanged = !landed.isEmpty || current.count != positions.count
        let previous = positions
        positions = current

        guard !current.isEmpty else {
            var events: [GestureEvent] = []
            if let force = pendingForce {
                pendingForce = nil
                events.append(GestureEvent(force.gesture))
            }
            guard var s = session else { return events }
            session = nil
            if s.pressed, stage > 0 { releasedAfterLift = (s.pressFingers, s.maxStage) }
            let g = end(s).map { tapOrDouble($0, s) }
            s.done = s.done || g != nil
            ended = (s, t)
            return events + (g.map { [GestureEvent($0)] } ?? [])
        }
        let resumed = ended.flatMap { t - $0.at < Self.liftGrace ? $0.session : nil }
        ended = nil
        var s = session ?? resumed ?? Session(start: t, last: t, countSince: t)
        var events: [GestureEvent] = []
        if let tip = s.tip, current[tip.tapper] == nil {
            s.tip = nil
            if let side = tipTap(s, tip, t) {
                s.tipTaps += 1
                events.append(GestureEvent(.tipTap(side: side, resting: tip.rest.count)))
            }
        }
        s.last = t
        for (id, p) in current {
            var track = s.tracks[id] ?? Track(start: p, down: t)
            track.travel = max(track.travel, (p - track.start).length)
            s.tracks[id] = track
        }
        if setChanged {
            s.countSince = t
            s.baseline = current
            s.history = []
            s.tip = nil
            let rest = Array(previous.keys)
            if landed.count == 1, let tapper = landed.first, Gesture.tipTapResting.contains(rest.count),
               rest.allSatisfy({ id in
                   guard current[id] != nil, let r = s.tracks[id] else { return false }
                   return t - r.down >= tuning.restTime && r.travel <= tuning.restMaxMove
               }) {
                s.tip = (rest, tapper, t)
            }
        }
        s.maxCount = max(s.maxCount, current.count)
        if s.maxCount == 1, let (id, p) = current.first, let track = s.tracks[id] {
            events += oneFinger(&s, track, p)
        }
        if let force = pendingForce, let d = forceSwipe(force) {
            pendingForce = nil
            events.append(GestureEvent(.forceSwipe(fingers: force.fingers, direction: d)))
        }
        if !s.done, current.count >= 2, current.count == s.maxCount, let g = multiFinger(&s, t) {
            if g == s.chain {
                // Still the same stroke as the step that fired: follow it, so a turn is measured from here.
                s.baseline = current
                s.history = []
            } else {
                events.append(GestureEvent(g, after: s.chain))
                step(&s, g, current)
            }
        }
        if !s.done, s.chain == nil, !s.pressed, Gesture.holdFingers.contains(current.count), current.count == s.maxCount,
           t - s.countSince >= tuning.holdTime, s.tracks.values.allSatisfy({ $0.travel <= tuning.holdMaxMove }),
           wants(.hold(fingers: current.count)) {
            let g = Gesture.hold(fingers: current.count)
            events.append(GestureEvent(g))
            step(&s, g, current)
        }
        session = s
        return events
    }

    /// A step fired. If a binding continues after it, keep the touch open and measure the next motion from here.
    private func step(_ s: inout Session, _ g: Gesture, _ current: [Int: Point]) {
        if continues(g) {
            s.chain = g
            s.baseline = current
            s.history = []
        } else {
            s.done = true
        }
    }

    /// The trackpad's pressure stage changed: 0 released, 1 clicked, 2 force clicked. A press claims the touch,
    /// so it is not also a tap, swipe or hold. A click fires on release, since every force click starts as one.
    public func pressure(_ newStage: Int) -> [GestureEvent] {
        let old = stage
        stage = newStage
        var events: [GestureEvent] = []
        if newStage >= 1, var s = session {
            if !s.pressed { s.pressFingers = positions.count }
            s.pressed = true
            s.done = true
            s.maxStage = max(s.maxStage, newStage)
            session = s
            if newStage >= 2, old < 2, s.maxStage == 2, pendingForce == nil, let g = forceClick() {
                let n = positions.count
                if Gesture.Direction.allCases.contains(where: { wants(.forceSwipe(fingers: n, direction: $0)) }) {
                    pendingForce = PendingForce(gesture: g, fingers: n, start: positions)
                } else {
                    events.append(GestureEvent(g))
                }
            }
        }
        if newStage == 0, old > 0 {
            if let force = pendingForce {
                pendingForce = nil
                events.append(GestureEvent(force.gesture))
            } else if let s = session, s.maxStage == 1, Gesture.clickFingers.contains(s.pressFingers) {
                events.append(GestureEvent(.click(fingers: s.pressFingers)))
            } else if session == nil, let r = releasedAfterLift, r.maxStage == 1, Gesture.clickFingers.contains(r.fingers) {
                events.append(GestureEvent(.click(fingers: r.fingers)))
            }
            releasedAfterLift = nil
        }
        return events
    }

    /// Which force click the fingers down now make, or nil with none down.
    private func forceClick() -> Gesture? {
        guard !positions.isEmpty else { return nil }
        if positions.count == 1, let p = positions.values.first, let c = corner(p, zone: tuning.cornerForceZone) { return .cornerForceClick(corner: c) }
        return .forceClick(fingers: min(positions.count, Gesture.forceClickFingers.upperBound))
    }

    private func forceSwipe(_ force: PendingForce) -> Gesture.Direction? {
        let moved = force.start.compactMap { id, p in positions[id].map { $0 - p } }
        guard !moved.isEmpty else { return nil }
        let offset = moved.reduce(Point.zero, +) / Double(moved.count)
        guard offset.length >= tuning.forceSwipeDistance else { return nil }
        return dominantDirection(offset)
    }

    /// A tap that follows a tap with the same fingers closely enough is a double tap.
    private func tapOrDouble(_ g: Gesture, _ s: Session) -> Gesture {
        guard case let .tap(n) = g else { return g }
        if let last = lastTap, last.fingers == n, s.start - last.end <= tuning.doubleTapGap {
            lastTap = nil
            return .doubleTap(fingers: n)
        }
        lastTap = (n, s.last)
        return g
    }

    private func end(_ s: Session) -> Gesture? {
        let duration = s.last - s.start
        guard !s.done, s.tipTaps == 0, (tuning.tapMinDuration...tuning.tapMaxDuration).contains(duration),
              s.tracks.values.allSatisfy({ $0.travel <= tuning.tapMaxMove }) else { return nil }
        if s.maxCount == 1, let p = s.tracks.values.first?.start, let c = corner(p) { return .cornerTap(corner: c) }
        return .tap(fingers: min(s.maxCount, Gesture.tapFingers.upperBound))
    }

    private func oneFinger(_ s: inout Session, _ track: Track, _ p: Point) -> [GestureEvent] {
        if let slide = s.slide {
            let along = Self.along(slide.edge, p - track.start)
            s.slide?.reported = along
            return along == slide.reported ? [] : [GestureEvent(.edgeSlide(edge: slide.edge), delta: along - slide.reported)]
        }
        guard !s.done, let edge = edge(track.start) else { return [] }
        let d = p - track.start
        let inward = Self.inward(edge, d), along = Self.along(edge, d)
        if inward >= tuning.edgeSwipeDistance, inward >= tuning.dominance * abs(along) {
            s.done = true
            return [GestureEvent(.edgeSwipe(edge: edge))]
        }
        if abs(along) >= tuning.edgeSlideStart, abs(along) >= tuning.dominance * max(inward, 0) {
            s.done = true
            s.slide = (edge, along)
            return [GestureEvent(.edgeSlide(edge: edge), delta: along)]
        }
        return []
    }

    /// The nearest edge within `edgeZone`.
    private func edge(_ p: Point) -> Gesture.Edge? {
        let distances: [(Gesture.Edge, Double)] = [(.left, p.x), (.right, 1 - p.x), (.bottom, p.y), (.top, 1 - p.y)]
        return distances.filter { $0.1 <= tuning.edgeZone }.min { $0.1 < $1.1 }?.0
    }

    private static func inward(_ edge: Gesture.Edge, _ d: Point) -> Double {
        switch edge {
        case .left: d.x
        case .right: -d.x
        case .bottom: d.y
        case .top: -d.y
        }
    }

    /// Positive is up along the left and right edges, right along the top and bottom ones.
    private static func along(_ edge: Gesture.Edge, _ d: Point) -> Double {
        switch edge {
        case .left, .right: d.y
        case .top, .bottom: d.x
        }
    }

    /// Left or right of the resting fingers, or between two of them.
    private func tipTap(_ s: Session, _ tip: (rest: [Int], tapper: Int, landed: Double), _ t: Double) -> Gesture.Side? {
        let resting = tip.rest.compactMap { id in s.tracks[id].flatMap { $0.travel <= tuning.restMaxMove ? positions[id] : nil } }
        guard !s.done, resting.count == tip.rest.count, let tapper = s.tracks[tip.tapper],
              t - tip.landed <= tuning.tapMaxDuration, tapper.travel <= tuning.tapMaxMove,
              let minX = resting.map(\.x).min(), let maxX = resting.map(\.x).max() else { return nil }
        if tapper.start.x < minX { return .left }
        if tapper.start.x > maxX || resting.count == 1 { return .right }
        return .middle
    }

    private func corner(_ p: Point, zone: Double? = nil) -> Gesture.Corner? {
        let z = zone ?? tuning.cornerZone
        switch (p.x <= z, p.x >= 1 - z, p.y <= z, p.y >= 1 - z) {
        case (true, _, _, true): return .topLeft
        case (_, true, _, true): return .topRight
        case (true, _, true, _): return .bottomLeft
        case (_, true, true, _): return .bottomRight
        default: return nil
        }
    }

    /// Swipe, pinch and rotation each get a score of signal / threshold; the first to reach 1 wins,
    /// the larger one if several cross in the same frame.
    private func multiFinger(_ s: inout Session, _ t: Double) -> Gesture? {
        let ids = positions.keys.sorted()
        // Six or more contacts are five fingers plus an unfiltered thumb or palm edge.
        let fingers = min(ids.count, Gesture.swipeFingers.upperBound, Gesture.pinchFingers.upperBound)
        let now = ids.map { positions[$0]! }
        let base = ids.map { s.baseline[$0] ?? positions[$0]! }
        let offset = zip(now, base).reduce(Point.zero) { $0 + ($1.0 - $1.1) } / Double(ids.count)
        s.history.append((t, offset))
        s.history.removeAll { t - $0.t > tuning.speedWindow }

        var candidates: [(Gesture, Double)] = []
        if let old = s.history.first, t > old.t, (offset - old.offset).length / (t - old.t) >= tuning.swipeMinSpeed,
           let direction = dominantDirection(offset) {
            candidates.append((.swipe(fingers: fingers, direction: direction), offset.length / tuning.swipeDistance))
        }
        let spreadNow = spread(now), spreadBase = spread(base)
        if spreadBase >= tuning.minSpread, spreadNow > 0 {
            let r = log(spreadNow / spreadBase)
            candidates.append((.pinch(fingers: fingers, direction: r < 0 ? .pinchIn : .pinchOut), abs(r) / tuning.pinchLogRatio))
            if ids.count == 2 {
                let a = remainder(angle(now) - angle(base), 2 * .pi)
                candidates.append((.rotate(a < 0 ? .clockwise : .counterClockwise), abs(a) / tuning.rotateAngle))
            }
        }
        return candidates.filter { $0.1 >= 1 }.max { $0.1 < $1.1 }?.0
    }

    private func spread(_ points: [Point]) -> Double {
        let c = points.reduce(Point.zero, +) / Double(points.count)
        return points.reduce(0) { $0 + ($1 - c).length } / Double(points.count)
    }

    private func angle(_ p: [Point]) -> Double { atan2(p[1].y - p[0].y, p[1].x - p[0].x) }

    private func dominantDirection(_ d: Point) -> Gesture.Direction? {
        if abs(d.x) >= tuning.dominance * abs(d.y) { return d.x < 0 ? .left : .right }
        if abs(d.y) >= tuning.dominance * abs(d.x) { return d.y < 0 ? .down : .up }
        return nil
    }
}

struct Point: Equatable {
    var x: Double
    var y: Double
    static let zero = Point(x: 0, y: 0)
    static func + (a: Point, b: Point) -> Point { Point(x: a.x + b.x, y: a.y + b.y) }
    static func - (a: Point, b: Point) -> Point { Point(x: a.x - b.x, y: a.y - b.y) }
    static func / (a: Point, k: Double) -> Point { Point(x: a.x / k, y: a.y / k) }
    var length: Double { (x * x + y * y).squareRoot() }
}
