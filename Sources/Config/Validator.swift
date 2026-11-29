// SPDX-License-Identifier: GPL-3.0-or-later

import Model

public struct ValidationWarning: Equatable, Sendable {
    public enum Kind: Sendable { case duplicateTrigger, adjustOnDiscreteGesture, discreteActionOnContinuousGesture }

    public var kind: Kind
    public var bindingIDs: [Binding.ID]
    public var message: String
}

public enum Validator {
    /// Problems the editor can show next to the offending bindings. None of them stop the config loading.
    public static func warnings(for bindings: [Binding]) -> [ValidationWarning] {
        var result: [ValidationWarning] = []
        for (i, a) in bindings.enumerated() {
            if a.enabled {
                switch (a.gesture.isContinuous, a.action) {
                case (false, .adjust):
                    result.append(.init(kind: .adjustOnDiscreteGesture, bindingIDs: [a.id],
                                        message: "“\(a.gestureDescription)” fires once, so it can’t adjust a value. Choose a slide along an edge, or another action."))
                case (true, let action) where !isAdjust(action):
                    result.append(.init(kind: .discreteActionOnContinuousGesture, bindingIDs: [a.id],
                                        message: "“\(a.gestureDescription)” is a slide, so it can only adjust volume or brightness."))
                default: break
                }
            }
            for b in bindings[(i + 1)...] where a.enabled && b.enabled && a.gesture == b.gesture && a.after == b.after
                && a.modifiers == b.modifiers && overlap(a, b) {
                result.append(.init(kind: .duplicateTrigger, bindingIDs: [a.id, b.id],
                                    message: "Another gesture is also set to “\(a.gestureDescription)”. Only one of them runs while both are on."))
            }
        }
        return result
    }

    private static func isAdjust(_ action: Action) -> Bool {
        if case .adjust = action { return true }
        return false
    }

    private static func overlap(_ a: Binding, _ b: Binding) -> Bool {
        a.place == b.place && ((a.isGlobal && b.isGlobal) || !Set(a.apps).isDisjoint(with: b.apps))
    }

}
