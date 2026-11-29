// SPDX-License-Identifier: GPL-3.0-or-later

/// A recognised trackpad gesture. Its `id` is the stable, human-readable form used in the config file.
public enum Gesture: Hashable, Sendable {
    case swipe(fingers: Int, direction: Direction)
    case tap(fingers: Int)
    /// Two taps with the same number of fingers in quick succession.
    case doubleTap(fingers: Int)
    /// Fingers rest without moving until the gesture fires.
    case hold(fingers: Int)
    /// A normal physical click with this many fingers (three or more; fewer are ordinary clicks).
    case click(fingers: Int)
    case pinch(fingers: Int, direction: PinchDirection)
    case rotate(Rotation)
    /// One or two fingers rest, another taps beside them: left, right, or with two resting, between them (middle).
    case tipTap(side: Side, resting: Int = 1)
    /// One finger starts at an edge and swipes inward.
    case edgeSwipe(edge: Edge)
    /// One finger taps inside a corner.
    case cornerTap(corner: Corner)
    /// One finger slides along an edge; continuous, reports a delta while moving.
    case edgeSlide(edge: Edge)
    /// The trackpad pressed past the normal click (Force Touch trackpads), with this many fingers on it.
    case forceClick(fingers: Int)
    /// One finger force clicks inside a corner.
    case cornerForceClick(corner: Corner)
    /// Press hard, then swipe while still pressing.
    case forceSwipe(fingers: Int, direction: Direction)

    public enum Direction: String, Sendable, CaseIterable { case left, right, up, down }
    public enum PinchDirection: String, Sendable, CaseIterable { case pinchIn = "in", pinchOut = "out" }
    public enum Rotation: String, Sendable, CaseIterable { case clockwise = "cw", counterClockwise = "ccw" }
    public enum Side: String, Sendable, CaseIterable { case left, middle, right }
    public enum Edge: String, Sendable, CaseIterable { case left, right, top, bottom }
    public enum Corner: String, Sendable, CaseIterable {
        case topLeft = "topleft", topRight = "topright", bottomLeft = "bottomleft", bottomRight = "bottomright"
    }

    public static let swipeFingers = 2...5
    public static let tapFingers = 1...5
    public static let pinchFingers = 2...5
    public static let forceClickFingers = 1...5
    public static let doubleTapFingers = 1...5
    /// One resting finger is just the pointer; holding starts at two.
    public static let holdFingers = 2...5
    /// One- and two-finger clicks are the ordinary and the secondary click.
    public static let clickFingers = 3...5
    public static let forceSwipeFingers = 1...5
    /// Fingers resting during a TipTap.
    public static let tipTapResting = 1...2

    /// Fingers on the trackpad while the gesture happens.
    public var fingers: Int {
        switch self {
        case let .swipe(n, _), let .tap(n), let .doubleTap(n), let .hold(n), let .click(n), let .pinch(n, _),
             let .forceClick(n), let .forceSwipe(n, _): n
        case .rotate: 2
        case let .tipTap(_, r): r + 1
        case .edgeSwipe, .cornerTap, .edgeSlide, .cornerForceClick: 1
        }
    }

    /// A second step can follow this one without the fingers lifting.
    public var canContinue: Bool {
        switch self {
        case .swipe, .pinch, .rotate, .hold: true
        default: false
        }
    }

    /// The side of a TipTap, nil for other gestures.
    public var tipTapSide: Side? {
        if case let .tipTap(s, _) = self { return s }
        return nil
    }

    public var isContinuous: Bool {
        if case .edgeSlide = self { return true }
        return false
    }

    public var id: String {
        switch self {
        case let .swipe(n, d): "swipe.\(n).\(d.rawValue)"
        case let .tap(n): "tap.\(n)"
        case let .doubleTap(n): "doubletap.\(n)"
        case let .hold(n): "hold.\(n)"
        case let .click(n): "click.\(n)"
        case let .pinch(n, d): "pinch.\(n).\(d.rawValue)"
        case let .rotate(r): "rotate.\(r.rawValue)"
        // One resting finger keeps the original id.
        case let .tipTap(s, r): r == 1 ? "tiptap.\(s.rawValue)" : "tiptap.\(r).\(s.rawValue)"
        case let .edgeSwipe(e): "edgeswipe.\(e.rawValue)"
        case let .cornerTap(c): "cornertap.\(c.rawValue)"
        case let .edgeSlide(e): "edgeslide.\(e.rawValue)"
        case let .forceClick(n): "forceclick.\(n)"
        case let .cornerForceClick(c): "cornerforceclick.\(c.rawValue)"
        case let .forceSwipe(n, d): "forceswipe.\(n).\(d.rawValue)"
        }
    }

    public init?(id: String) {
        let p = id.split(separator: ".", omittingEmptySubsequences: false).map(String.init)
        func fingers(_ s: String, _ range: ClosedRange<Int>) -> Int? {
            Int(s).flatMap { range.contains($0) ? $0 : nil }
        }
        switch (p.first, p.count) {
        case ("swipe", 3):
            guard let n = fingers(p[1], Self.swipeFingers), let d = Direction(rawValue: p[2]) else { return nil }
            self = .swipe(fingers: n, direction: d)
        case ("tap", 2):
            guard let n = fingers(p[1], Self.tapFingers) else { return nil }
            self = .tap(fingers: n)
        case ("doubletap", 2):
            guard let n = fingers(p[1], Self.doubleTapFingers) else { return nil }
            self = .doubleTap(fingers: n)
        case ("hold", 2):
            guard let n = fingers(p[1], Self.holdFingers) else { return nil }
            self = .hold(fingers: n)
        case ("click", 2):
            guard let n = fingers(p[1], Self.clickFingers) else { return nil }
            self = .click(fingers: n)
        case ("forceswipe", 3):
            guard let n = fingers(p[1], Self.forceSwipeFingers), let d = Direction(rawValue: p[2]) else { return nil }
            self = .forceSwipe(fingers: n, direction: d)
        case ("pinch", 3):
            guard let n = fingers(p[1], Self.pinchFingers), let d = PinchDirection(rawValue: p[2]) else { return nil }
            self = .pinch(fingers: n, direction: d)
        case ("rotate", 2):
            guard let r = Rotation(rawValue: p[1]) else { return nil }
            self = .rotate(r)
        case ("tiptap", 2):
            guard let s = Side(rawValue: p[1]), s != .middle else { return nil }
            self = .tipTap(side: s)
        case ("tiptap", 3):
            guard let r = fingers(p[1], Self.tipTapResting), let s = Side(rawValue: p[2]), s != .middle || r == 2 else { return nil }
            self = .tipTap(side: s, resting: r)
        case ("edgeswipe", 2):
            guard let e = Edge(rawValue: p[1]) else { return nil }
            self = .edgeSwipe(edge: e)
        case ("cornertap", 2):
            guard let c = Corner(rawValue: p[1]) else { return nil }
            self = .cornerTap(corner: c)
        case ("edgeslide", 2):
            guard let e = Edge(rawValue: p[1]) else { return nil }
            self = .edgeSlide(edge: e)
        case ("forceclick", 2):
            guard let n = fingers(p[1], Self.forceClickFingers) else { return nil }
            self = .forceClick(fingers: n)
        case ("cornerforceclick", 2):
            guard let c = Corner(rawValue: p[1]) else { return nil }
            self = .cornerForceClick(corner: c)
        default:
            return nil
        }
    }
}

extension Gesture: Codable {
    public init(from decoder: Decoder) throws {
        let c = try decoder.singleValueContainer()
        let s = try c.decode(String.self)
        guard let g = Gesture(id: s) else {
            throw DecodingError.dataCorruptedError(in: c, debugDescription: "Unknown gesture \"\(s)\"")
        }
        self = g
    }

    public func encode(to encoder: Encoder) throws {
        var c = encoder.singleValueContainer()
        try c.encode(id)
    }
}

/// What the recogniser emits. Discrete gestures fire once with `delta == nil`;
/// continuous ones fire repeatedly with a signed delta (positive = right/up).
public struct GestureEvent: Equatable, Sendable {
    public var gesture: Gesture
    public var delta: Double?
    /// The step this one followed without the fingers lifting ("and then"), if any.
    public var after: Gesture?

    public init(_ gesture: Gesture, delta: Double? = nil, after: Gesture? = nil) {
        self.gesture = gesture
        self.delta = delta
        self.after = after
    }
}
