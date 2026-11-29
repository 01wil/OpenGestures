// SPDX-License-Identifier: GPL-3.0-or-later

import Foundation
import Model

public struct SystemGestureConflict: Equatable, Sendable {
    public var bindingIDs: [Binding.ID]
    public var message: String
}

public enum SystemGestureConflicts {
    public static let builtInDomain = "com.apple.AppleMultitouchTrackpad"
    public static let bluetoothDomain = "com.apple.driver.AppleBluetoothMultitouch.trackpad"

    private struct Rule: Sendable {
        var key: String
        var matches: @Sendable (Gesture) -> Bool
        var message: String
    }

    // Keys are the ones System Settings › Trackpad writes. Values are not documented by Apple; as observed
    // here and in community references (e.g. macos-defaults.com, dotfiles gists): 0 = off, non-zero = on
    // (2 for most gestures, 1 for ThreeFingerDrag and the "swipe between pages" variant of
    // ThreeFingerHorizSwipeGesture, 3 for the right-edge swipe). So "non-zero" is treated as enabled.
    private static let rules: [Rule] = [
        Rule(key: "TrackpadFourFingerHorizSwipeGesture",
             // macOS treats five fingers as four for its swipes.
             matches: { swipe($0, 4, [.left, .right]) || swipe($0, 5, [.left, .right]) },
             message: "macOS also switches desktops and full-screen apps with this swipe (Trackpad › More Gestures). It reacts to five fingers too."),
        Rule(key: "TrackpadFourFingerVertSwipeGesture",
             matches: { swipe($0, 4, [.up, .down]) || swipe($0, 5, [.up, .down]) },
             message: "macOS also opens Mission Control or App Exposé with this swipe (Trackpad › More Gestures). It reacts to five fingers too."),
        Rule(key: "TrackpadThreeFingerHorizSwipeGesture",
             matches: { swipe($0, 3, [.left, .right]) },
             message: "macOS also swipes between pages or full-screen apps with this swipe (Trackpad › More Gestures)."),
        Rule(key: "TrackpadThreeFingerVertSwipeGesture",
             matches: { swipe($0, 3, [.up, .down]) },
             message: "macOS also opens Mission Control or App Exposé with this swipe (Trackpad › More Gestures)."),
        Rule(key: "TrackpadThreeFingerDrag",
             matches: { swipe($0, 3, Set(Gesture.Direction.allCases)) },
             message: "macOS also drags with three fingers (Accessibility › Pointer Control › Trackpad Options), so this swipe moves what’s under the pointer too."),
        Rule(key: "TrackpadFourFingerPinchGesture",
             matches: { pinch($0, 4) },
             message: "macOS also opens Launchpad or shows the desktop with this pinch (Trackpad › More Gestures)."),
        Rule(key: "TrackpadFiveFingerPinchGesture",
             // macOS starts tracking its pinch as soon as five fingers touch, so any 5-finger gesture can trip it.
             matches: { g in
                 switch g {
                 case let .swipe(n, _), let .tap(n), let .pinch(n, _): n == 5
                 default: false
                 }
             },
             message: "Five fingers can set off macOS’s pinch for Launchpad and Show Desktop. If they misbehave, turn that pinch off (Trackpad › More Gestures)."),
        Rule(key: "TrackpadThreeFingerTapGesture",
             matches: { $0 == .tap(fingers: 3) },
             message: "macOS also looks up words with a three-finger tap (Trackpad › Point & Click)."),
        Rule(key: "TrackpadTwoFingerFromRightEdgeSwipeGesture",
             matches: { $0 == .edgeSwipe(edge: .right) },
             message: "macOS also opens Notification Center with this swipe (Trackpad › More Gestures)."),
    ]

    private static func swipe(_ g: Gesture, _ fingers: Int, _ directions: Set<Gesture.Direction>) -> Bool {
        if case let .swipe(n, d) = g { return n == fingers && directions.contains(d) }
        return false
    }

    private static func pinch(_ g: Gesture, _ fingers: Int) -> Bool {
        if case let .pinch(n, _) = g { return n == fingers }
        return false
    }

    /// Pure: which enabled bindings clash with a macOS gesture that is switched on in either trackpad domain.
    public static func find(_ bindings: [Binding], builtInTrackpad: [String: Any], bluetoothTrackpad: [String: Any]) -> [SystemGestureConflict] {
        let active = bindings.filter(\.enabled)
        return rules.compactMap { rule in
            let on = [builtInTrackpad, bluetoothTrackpad].contains { ($0[rule.key] as? Int ?? 0) != 0 }
            let hits = active.filter { rule.matches($0.gesture) }
            return on && !hits.isEmpty ? SystemGestureConflict(bindingIDs: hits.map(\.id), message: rule.message) : nil
        }
    }

    /// macOS's three-finger drag is on for either trackpad (read-only).
    public static var threeFingerDragOnThisMac: Bool {
        [builtInDomain, bluetoothDomain].contains { (UserDefaults.standard.persistentDomain(forName: $0)?["TrackpadThreeFingerDrag"] as? Int ?? 0) != 0 }
    }

    /// Reads the real preferences (read-only).
    public static func findOnThisMac(_ bindings: [Binding]) -> [SystemGestureConflict] {
        func read(_ domain: String) -> [String: Any] {
            UserDefaults.standard.persistentDomain(forName: domain) ?? [:]
        }
        return find(bindings, builtInTrackpad: read(builtInDomain), bluetoothTrackpad: read(bluetoothDomain))
    }
}
