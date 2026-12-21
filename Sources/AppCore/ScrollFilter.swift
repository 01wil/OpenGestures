// SPDX-License-Identifier: GPL-3.0-or-later

/// Pure: what the suppression tap does with one event while a claimed gesture is under way. Values are the raw
/// CGEvent fields, so this can be tested without a window server.
public struct ScrollFilter: Sendable {
    public enum Verdict: Equatable, Sendable {
        case pass
        case drop
        /// Pass with the scroll deltas set to zero, so an app that saw a scroll begin also sees it end.
        case passZeroed
        /// A new scroll started after the fingers lifted: the gesture is over, stop filtering and pass.
        case passAndDisarm
    }

    // CGScrollPhase and CGMomentumScrollPhase raw values.
    static let began: Int64 = 1, changed: Int64 = 2, ended: Int64 = 4, cancelled: Int64 = 8, mayBegin: Int64 = 128
    static let momentumEnd: Int64 = 3

    /// Gesture-event subtypes apps act on: rotate, magnify, navigation swipe, smart zoom. Touches and pressure pass.
    static let droppedSubtypes: Set<Int64> = [5, 8, 16, 22]

    /// The Dock's own dock-swipe events (Mission Control, App Exposé, Spaces, Launchpad, Show Desktop) arrive
    /// as a type 30 event with subtype 23 (kIOHIDEventTypeDockSwipe). They drive the system UI, not an app.
    public static let dockSwipeSubtype: Int64 = 23

    private var swallowMomentum = false
    /// All fingers are off the trackpad; only the momentum of the claimed gesture is still being swallowed.
    private var lifted = false

    public init() {}

    public mutating func fingersLifted() { lifted = true }

    /// A new claimed touch started before the filter switched off: it is not "after the lift" any more.
    public mutating func fingersDown() { lifted = false }

    public mutating func scroll(phase: Int64, momentum: Int64, continuous: Bool) -> Verdict {
        guard continuous else { return .pass }
        if momentum != 0 {
            guard swallowMomentum else { return .pass }
            if momentum == Self.momentumEnd { swallowMomentum = false }
            return .drop
        }
        if lifted, phase == Self.began || phase == Self.mayBegin { return .passAndDisarm }
        switch phase {
        case Self.changed: return .drop
        case Self.ended:
            swallowMomentum = true
            return .passZeroed
        case Self.cancelled:
            swallowMomentum = false
            return .passZeroed
        default: return .passZeroed
        }
    }

    public func gesture(subtype: Int64) -> Verdict {
        guard Self.droppedSubtypes.contains(subtype) else { return .pass }
        // After the lift only momentum belongs to the claimed gesture; a new pinch or swipe is the user's.
        return lifted ? .passAndDisarm : .drop
    }

    /// Rotate, magnify, swipe and smart zoom events (types 18, 30, 31, 32).
    public func otherGesture() -> Verdict { lifted ? .passAndDisarm : .drop }

    /// Any gesture-type event, by its raw CGEvent type and the subtype in field 110. The Dock reports its own
    /// swipe as type 30 (magnify) with subtype 23. Dropping it leaves Mission Control, App Exposé and the
    /// others stuck halfway: it is the system's gesture, not an app's response to the claimed one, so it
    /// always passes. The older rotate/magnify/swipe/smart-zoom events (18, 30, 31, 32) keep being dropped.
    public func gesture(type: Int64, subtype: Int64) -> Verdict {
        if type == 30, subtype == Self.dockSwipeSubtype { return .pass }
        if type == 29 { return gesture(subtype: subtype) }
        return otherGesture()
    }
}
