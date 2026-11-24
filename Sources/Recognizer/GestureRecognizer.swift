// SPDX-License-Identifier: GPL-3.0-or-later

import Foundation
import Model

/// Turns a stream of `TouchFrame`s into `GestureEvent`s. Not thread-safe; feed it from one queue.
public final class GestureRecognizer {
    public var tuning: Tuning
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
        /// A second finger landed next to a resting one.
        var tip: (rest: Int, tapper: Int, landed: Double)?
        var tipTaps = 0
        /// The edge a one-finger slide runs along, and how far along it has been reported so far.
        var slide: (edge: Gesture.Edge, reported: Double)?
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

    public init(tuning: Tuning = .init()) {
        self.tuning = tuning
    }

    /// Fingers on the trackpad now, palms and unconfirmed contacts not counted.
    public var fingersDown: Int { positions.count }

    /// macOS reported a force click: which one it is for the fingers down now, or nil with none down. The touch
    /// is claimed, so nothing else fires until all fingers lift (the press is not also a tap).
    public func forceClick() -> Gesture? {
        guard !positions.isEmpty else { return nil }
        session?.done = true
        if positions.count == 1, let p = positions.values.first, let c = corner(p, zone: tuning.cornerForceZone) { return .cornerForceClick(corner: c) }
        return .forceClick(fingers: min(positions.count, Gesture.forceClickFingers.upperBound))
    }

    public func reset() {
        positions = [:]
        palms = []
        missing = [:]
        session = nil
        seen = [:]
        ended = nil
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
            guard var s = session else { return [] }
            session = nil
            let g = end(s)
            s.done = s.done || g != nil
            ended = (s, t)
            return g.map { [GestureEvent($0)] } ?? []
        }
        let resumed = ended.flatMap { t - $0.at < Self.liftGrace ? $0.session : nil }
        ended = nil
        var s = session ?? resumed ?? Session(start: t, last: t)
        var events: [GestureEvent] = []
        if let tip = s.tip, current[tip.tapper] == nil {
            s.tip = nil
            if let side = tipTap(s, tip, t) {
                s.tipTaps += 1
                events.append(GestureEvent(.tipTap(side: side)))
            }
        }
        s.last = t
        for (id, p) in current {
            var track = s.tracks[id] ?? Track(start: p, down: t)
            track.travel = max(track.travel, (p - track.start).length)
            s.tracks[id] = track
        }
        if setChanged {
            s.baseline = current
            s.history = []
            s.tip = nil
            if landed.count == 1, let tapper = landed.first, previous.count == 1, let rest = previous.keys.first,
               current[rest] != nil, let r = s.tracks[rest], t - r.down >= tuning.restTime, r.travel <= tuning.restMaxMove {
                s.tip = (rest, tapper, t)
            }
        }
        s.maxCount = max(s.maxCount, current.count)
        if s.maxCount == 1, let (id, p) = current.first, let track = s.tracks[id] {
            events += oneFinger(&s, track, p)
        }
        if !s.done, current.count >= 2, current.count == s.maxCount, let g = multiFinger(&s, t) {
            s.done = true
            events.append(GestureEvent(g))
        }
        session = s
        return events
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

    private func tipTap(_ s: Session, _ tip: (rest: Int, tapper: Int, landed: Double), _ t: Double) -> Gesture.Side? {
        guard !s.done, let rest = s.tracks[tip.rest], let tapper = s.tracks[tip.tapper], let restNow = positions[tip.rest],
              t - tip.landed <= tuning.tapMaxDuration, tapper.travel <= tuning.tapMaxMove,
              rest.travel <= tuning.restMaxMove else { return nil }
        return tapper.start.x < restNow.x ? .left : .right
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
