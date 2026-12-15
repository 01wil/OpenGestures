// SPDX-License-Identifier: GPL-3.0-or-later

import Localization

extension Gesture {
    private static func fingers(_ n: Int) -> String { n == 1 ? L10n.t("1 finger") : L10n.t("%d fingers", n) }

    /// What the user does, completing "When I …" (lowercase, no place, no keys).
    public var phrase: String {
        let f = Self.fingers
        return switch self {
        case let .swipe(n, d): L10n.t("swipe %@ with %@", L10n.t(d.rawValue), f(n))
        case let .tap(n): L10n.t("tap with %@", f(n))
        case let .doubleTap(n): L10n.t("double-tap with %@", f(n))
        case let .hold(n): L10n.t("rest %@ without moving", f(n))
        case let .click(n): L10n.t("click with %@", f(n))
        case let .forceClick(n): L10n.t("force click with %@", f(n))
        case let .cornerForceClick(c): L10n.t("force click the %@ corner", c.title)
        case let .forceSwipe(n, d): L10n.t("force click with %@ and swipe %@", f(n), L10n.t(d.rawValue))
        case let .pinch(n, d): d == .pinchIn
            ? L10n.t("pinch in with %@", f(n))
            : L10n.t("spread out with %@", f(n))
        case let .rotate(r): L10n.t("rotate 2 fingers %@", L10n.t(r == .clockwise ? "clockwise" : "counterclockwise"))
        case let .tipTap(s, r) where r == 1: L10n.t("rest a finger and tap to its %@", L10n.t(s.rawValue))
        case let .tipTap(s, _): s == .middle
            ? L10n.t("rest two fingers and tap between them")
            : L10n.t("rest two fingers and tap to their %@", L10n.t(s.rawValue))
        case let .edgeSwipe(e): L10n.t("swipe in from the %@ edge", L10n.t(e.rawValue))
        case let .cornerTap(c): L10n.t("tap the %@ corner", c.title)
        case let .edgeSlide(e): L10n.t("slide along the %@ edge", L10n.t(e.rawValue))
        }
    }

    /// The second step of a chain, after `previous`: short when the fingers stay the same ("then down").
    public func phrase(after previous: Gesture) -> String {
        if case let .swipe(n, d) = self, previous.fingers == n { return L10n.t("then %@", L10n.t(d.rawValue)) }
        return L10n.t("then %@", phrase)
    }
}

extension Binding {
    /// One line a person would say: "Swipe right with 5 fingers, then down, on a title bar, holding ⌘".
    public var gestureDescription: String {
        var parts: [String] = []
        if let after {
            parts = [after.phrase, gesture.phrase(after: after)]
        } else {
            parts = [gesture.phrase]
        }
        if place != .anywhere { parts.append(place.phrase) }
        if !modifiers.isEmpty { parts.append(L10n.t("holding %@", modifiers.symbols.joined())) }
        let text = parts.joined(separator: L10n.t(", "))
        return text.prefix(1).uppercased() + text.dropFirst()
    }
}

extension Place {
    public var phrase: String {
        switch self {
        case .anywhere: L10n.t("anywhere")
        case .titleBar: L10n.t("on a title bar")
        case .dock: L10n.t("on a Dock icon")
        case .menuBar: L10n.t("on the menu bar")
        case .fullScreen: L10n.t("in full screen")
        }
    }
}

extension Modifiers {
    /// Menu order: Control, Option, Shift, Command.
    public static let ordered: [(Modifiers, String)] = [(.control, "⌃"), (.option, "⌥"), (.shift, "⇧"), (.command, "⌘")]

    public var symbols: [String] { Self.ordered.filter { contains($0.0) }.map(\.1) }
}

extension Gesture.Corner {
    public var title: String {
        switch self {
        case .topLeft: L10n.t("top-left")
        case .topRight: L10n.t("top-right")
        case .bottomLeft: L10n.t("bottom-left")
        case .bottomRight: L10n.t("bottom-right")
        }
    }
}
