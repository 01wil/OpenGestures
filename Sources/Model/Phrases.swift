// SPDX-License-Identifier: GPL-3.0-or-later



extension Gesture {
    private static func fingers(_ n: Int) -> String { n == 1 ? "1 finger" : "\(n) fingers" }

    /// What the user does, completing "When I …" (lowercase, no place, no keys).
    public var phrase: String {
        let f = Self.fingers
        return switch self {
        case let .swipe(n, d): "swipe \(d.rawValue) with \(f(n))"
        case let .tap(n): "tap with \(f(n))"
        case let .doubleTap(n): "double-tap with \(f(n))"
        case let .hold(n): "rest \(f(n)) without moving"
        case let .click(n): "click with \(f(n))"
        case let .forceClick(n): "force click with \(f(n))"
        case let .cornerForceClick(c): "force click the \(c.title) corner"
        case let .forceSwipe(n, d): "force click with \(f(n)) and swipe \(d.rawValue)"
        case let .pinch(n, d): "\(d == .pinchIn ? "pinch in" : "spread out") with \(f(n))"
        case let .rotate(r): "rotate 2 fingers \(r == .clockwise ? "clockwise" : "counterclockwise")"
        case let .tipTap(s, r) where r == 1: "rest a finger and tap to its \(s.rawValue)"
        case let .tipTap(s, _): s == .middle ? "rest two fingers and tap between them" : "rest two fingers and tap to their \(s.rawValue)"
        case let .edgeSwipe(e): "swipe in from the \(e.rawValue) edge"
        case let .cornerTap(c): "tap the \(c.title) corner"
        case let .edgeSlide(e): "slide along the \(e.rawValue) edge"
        }
    }

    /// The second step of a chain, after `previous`: short when the fingers stay the same ("then down").
    public func phrase(after previous: Gesture) -> String {
        if case let .swipe(n, d) = self, previous.fingers == n { return "then \(d.rawValue)" }
        return "then \(phrase)"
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
        if !modifiers.isEmpty { parts.append("holding \(modifiers.symbols.joined())") }
        let text = parts.joined(separator: ", ")
        return text.prefix(1).uppercased() + text.dropFirst()
    }
}

extension Place {
    public var phrase: String {
        switch self {
        case .anywhere: "anywhere"
        case .titleBar: "on a title bar"
        case .dock: "on a Dock icon"
        case .menuBar: "on the menu bar"
        case .fullScreen: "in full screen"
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
        case .topLeft: "top-left"
        case .topRight: "top-right"
        case .bottomLeft: "bottom-left"
        case .bottomRight: "bottom-right"
        }
    }
}
