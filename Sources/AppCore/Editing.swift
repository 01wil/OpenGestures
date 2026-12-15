// SPDX-License-Identifier: GPL-3.0-or-later

import Config
import Model

public enum GestureKind: String, CaseIterable, Sendable {
    case swipe, tap, pinch, rotate, tipTap, edgeSwipe, cornerTap, edgeSlide, forceClick, cornerForceClick, doubleTap, hold, click, forceSwipe

    public var title: String {
        switch self {
        case .swipe: "Swipe"
        case .tap: "Tap"
        case .pinch: "Pinch"
        case .rotate: "Rotate"
        case .tipTap: "TipTap"
        case .edgeSwipe: "Swipe from edge"
        case .cornerTap: "Corner tap"
        case .edgeSlide: "Slide along edge"
        case .forceClick: "Force click"
        case .cornerForceClick: "Corner force click"
        case .doubleTap: "Double tap"
        case .hold: "Hold"
        case .click: "Click"
        case .forceSwipe: "Force swipe"
        }
    }

    public var fingers: ClosedRange<Int>? {
        switch self {
        case .swipe: Gesture.swipeFingers
        case .tap: Gesture.tapFingers
        case .pinch: Gesture.pinchFingers
        case .forceClick: Gesture.forceClickFingers
        case .doubleTap: Gesture.doubleTapFingers
        case .hold: Gesture.holdFingers
        case .click: Gesture.clickFingers
        case .forceSwipe: Gesture.forceSwipeFingers
        default: nil
        }
    }
}

/// Editor state for picking a gesture: every parameter keeps its value while the kind changes.
public struct GestureDraft: Equatable, Sendable {
    public var kind: GestureKind = .swipe
    public var fingers = 4
    public var direction: Gesture.Direction = .left
    public var pinch: Gesture.PinchDirection = .pinchIn
    public var rotation: Gesture.Rotation = .clockwise
    public var side: Gesture.Side = .left
    /// Fingers resting during a TipTap.
    public var resting = 1
    public var edge: Gesture.Edge = .left
    public var corner: Gesture.Corner = .topLeft

    public init(_ gesture: Gesture) {
        switch gesture {
        case let .swipe(n, d): (kind, fingers, direction) = (.swipe, n, d)
        case let .tap(n): (kind, fingers) = (.tap, n)
        case let .pinch(n, d): (kind, fingers, pinch) = (.pinch, n, d)
        case let .rotate(r): (kind, rotation) = (.rotate, r)
        case let .tipTap(s, r): (kind, side, resting) = (.tipTap, s, r)
        case let .edgeSwipe(e): (kind, edge) = (.edgeSwipe, e)
        case let .cornerTap(c): (kind, corner) = (.cornerTap, c)
        case let .edgeSlide(e): (kind, edge) = (.edgeSlide, e)
        case let .forceClick(n): (kind, fingers) = (.forceClick, n)
        case let .cornerForceClick(c): (kind, corner) = (.cornerForceClick, c)
        case let .doubleTap(n): (kind, fingers) = (.doubleTap, n)
        case let .hold(n): (kind, fingers) = (.hold, n)
        case let .click(n): (kind, fingers) = (.click, n)
        case let .forceSwipe(n, d): (kind, fingers, direction) = (.forceSwipe, n, d)
        }
    }

    public var gesture: Gesture {
        let n = kind.fingers.map { min(max(fingers, $0.lowerBound), $0.upperBound) } ?? fingers
        return switch kind {
        case .swipe: .swipe(fingers: n, direction: direction)
        case .tap: .tap(fingers: n)
        case .pinch: .pinch(fingers: n, direction: pinch)
        case .rotate: .rotate(rotation)
        case .tipTap: tipTap
        case .edgeSwipe: .edgeSwipe(edge: edge)
        case .cornerTap: .cornerTap(corner: corner)
        case .edgeSlide: .edgeSlide(edge: edge)
        case .forceClick: .forceClick(fingers: n)
        case .cornerForceClick: .cornerForceClick(corner: corner)
        case .doubleTap: .doubleTap(fingers: n)
        case .hold: .hold(fingers: n)
        case .click: .click(fingers: n)
        case .forceSwipe: .forceSwipe(fingers: n, direction: direction)
        }
    }

    /// Between the fingers needs two of them; with one, a middle tap becomes a right one.
    private var tipTap: Gesture {
        let r = min(max(resting, Gesture.tipTapResting.lowerBound), Gesture.tipTapResting.upperBound)
        return .tipTap(side: r == 1 && side == .middle ? .right : side, resting: r)
    }

    /// The sides a TipTap can have with this many resting fingers.
    public static func tipTapSides(resting: Int) -> [Gesture.Side] { resting == 2 ? Gesture.Side.allCases : [.left, .right] }

    public static let allGestures: [Gesture] =
        Gesture.swipeFingers.flatMap { n in Gesture.Direction.allCases.map { Gesture.swipe(fingers: n, direction: $0) } }
        + Gesture.tapFingers.map { Gesture.tap(fingers: $0) }
        + Gesture.pinchFingers.flatMap { n in Gesture.PinchDirection.allCases.map { Gesture.pinch(fingers: n, direction: $0) } }
        + Gesture.Rotation.allCases.map { Gesture.rotate($0) }
        + Gesture.tipTapResting.flatMap { r in tipTapSides(resting: r).map { Gesture.tipTap(side: $0, resting: r) } }
        + Gesture.Edge.allCases.map { Gesture.edgeSwipe(edge: $0) }
        + Gesture.Corner.allCases.map { Gesture.cornerTap(corner: $0) }
        + Gesture.Edge.allCases.map { Gesture.edgeSlide(edge: $0) }
        + Gesture.forceClickFingers.map { Gesture.forceClick(fingers: $0) }
        + Gesture.Corner.allCases.map { Gesture.cornerForceClick(corner: $0) }
        + Gesture.doubleTapFingers.map { Gesture.doubleTap(fingers: $0) }
        + Gesture.holdFingers.map { Gesture.hold(fingers: $0) }
        + Gesture.clickFingers.map { Gesture.click(fingers: $0) }
        + Gesture.forceSwipeFingers.flatMap { n in Gesture.Direction.allCases.map { Gesture.forceSwipe(fingers: n, direction: $0) } }
}

extension Configuration {
    public mutating func upsert(_ binding: Binding) {
        if let i = bindings.firstIndex(where: { $0.id == binding.id }) { bindings[i] = binding } else { bindings.append(binding) }
    }

    public mutating func remove(id: Binding.ID) {
        bindings.removeAll { $0.id == id }
    }

    public mutating func setEnabled(_ enabled: Bool, id: Binding.ID) {
        if let i = bindings.firstIndex(where: { $0.id == id }) { bindings[i].enabled = enabled }
    }

    /// Writes the editor's fields onto the binding as it is stored now, so what changed elsewhere meanwhile (such
    /// as `enabled`) survives. A new binding is appended. False, and nothing changes, when an existing one is gone.
    public mutating func save(_ fields: BindingFields, to binding: Binding, isNew: Bool) -> Bool {
        if let i = bindings.firstIndex(where: { $0.id == binding.id }) {
            bindings[i] = fields.applied(to: bindings[i])
            return true
        }
        guard isNew else { return false }
        bindings.append(fields.applied(to: binding))
        return true
    }
}

/// What the binding editor shows and changes. The rest of a binding (id, enabled) is left as it is.
public struct BindingFields: Equatable, Sendable {
    public var gesture: Gesture
    /// The first step of a chain, when this binding is its second step.
    public var after: Gesture?
    public var modifiers: Modifiers
    /// Empty means all apps.
    public var apps: [String]
    public var place: Place
    public var action: Action
    /// Empty means no name.
    public var name: String
    public var keepPointerStill: Bool
    /// Nil means no haptic feedback.
    public var haptic: HapticFeedback?

    public init(gesture: Gesture, after: Gesture? = nil, modifiers: Modifiers, apps: [String], place: Place = .anywhere,
                action: Action, name: String, keepPointerStill: Bool = true, haptic: HapticFeedback? = nil) {
        self.gesture = gesture
        self.after = after
        self.modifiers = modifiers
        self.apps = apps
        self.place = place
        self.action = action
        self.name = name
        self.keepPointerStill = keepPointerStill
        self.haptic = haptic
    }

    public init(_ binding: Binding) {
        self.init(gesture: binding.gesture, after: binding.after, modifiers: binding.modifiers, apps: binding.apps, place: binding.place,
                  action: binding.action, name: binding.name ?? "", keepPointerStill: binding.keepPointerStill, haptic: binding.haptic)
    }

    public func applied(to binding: Binding) -> Binding {
        var b = binding
        b.gesture = gesture
        b.after = after
        b.modifiers = modifiers
        b.apps = apps
        b.place = place
        b.action = action.normalized
        b.keepPointerStill = keepPointerStill
        b.haptic = haptic
        b.name = name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? nil : name
        return b
    }
}

/// Bindings sharing one scope: global (no apps) first, then each distinct app set in order of first appearance.
public struct BindingGroup: Identifiable, Equatable, Sendable {
    /// Sorted bundle identifiers; empty for global.
    public var apps: [String]
    public var bindings: [Binding]

    public var id: String { apps.joined(separator: ",") }

    public static func groups(_ bindings: [Binding]) -> [BindingGroup] {
        var result: [BindingGroup] = []
        for b in bindings {
            let key = b.apps.sorted()
            if let i = result.firstIndex(where: { $0.apps == key }) { result[i].bindings.append(b) }
            else { result.append(BindingGroup(apps: key, bindings: [b])) }
        }
        return result.filter(\.apps.isEmpty) + result.filter { !$0.apps.isEmpty }
    }
}
