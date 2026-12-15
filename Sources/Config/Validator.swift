// SPDX-License-Identifier: GPL-3.0-or-later

import Localization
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
                                        message: L10n.t("“%@” fires once, so it can’t adjust a value. Choose a slide along an edge, or another action.", a.gestureDescription)))
                case (true, let action) where !isAdjust(action):
                    result.append(.init(kind: .discreteActionOnContinuousGesture, bindingIDs: [a.id],
                                        message: L10n.t("“%@” is a slide, so it can only adjust volume or brightness.", a.gestureDescription)))
                default: break
                }
            }
            for b in bindings[(i + 1)...] where a.enabled && b.enabled && a.gesture == b.gesture && a.after == b.after
                && a.modifiers == b.modifiers && overlap(a, b) {
                result.append(.init(kind: .duplicateTrigger, bindingIDs: [a.id, b.id],
                                    message: L10n.t("Another gesture is also set to “%@”. Only one of them runs while both are on.", a.gestureDescription)))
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
