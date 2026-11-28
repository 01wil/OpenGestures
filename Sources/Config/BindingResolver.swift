// SPDX-License-Identifier: GPL-3.0-or-later

import Model

public enum BindingResolver {
    /// The binding to run for a recognised gesture, or nil. Modifiers must match exactly. `places` are the places
    /// the pointer is in. The most specific binding wins: a place beats anywhere, then an app beats all apps.
    public static func resolve(_ bindings: [Binding], gesture: Gesture, after: Gesture? = nil, modifiers: Modifiers, app: String?,
                               places: Set<Place> = []) -> Binding? {
        let matches = bindings.filter {
            $0.enabled && $0.gesture == gesture && $0.after == after && $0.modifiers == modifiers
                && ($0.place == .anywhere || places.contains($0.place))
        }
        for placed in [true, false] {
            let candidates = matches.filter { ($0.place != .anywhere) == placed }
            if let app, let specific = candidates.first(where: { $0.apps.contains(app) }) { return specific }
            if let global = candidates.first(where: \.isGlobal) { return global }
        }
        return nil
    }

    /// The places worth checking for this gesture: those some enabled binding for it is limited to.
    public static func places(_ bindings: [Binding], for gesture: Gesture) -> Set<Place> {
        Set(bindings.filter { $0.enabled && $0.gesture == gesture && $0.place != .anywhere }.map(\.place))
    }
}
