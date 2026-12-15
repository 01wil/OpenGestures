// SPDX-License-Identifier: GPL-3.0-or-later

import Foundation

/// A set of modifier keys. Encoded as a sorted array of short names: ["cmd","shift","ctrl","opt"].
public struct Modifiers: OptionSet, Hashable, Sendable {
    public let rawValue: Int
    public init(rawValue: Int) { self.rawValue = rawValue }

    public static let command = Modifiers(rawValue: 1 << 0)
    public static let shift = Modifiers(rawValue: 1 << 1)
    public static let control = Modifiers(rawValue: 1 << 2)
    public static let option = Modifiers(rawValue: 1 << 3)

    /// Encoding order and names.
    public static let named: [(Modifiers, String)] = [(.command, "cmd"), (.shift, "shift"), (.control, "ctrl"), (.option, "opt")]
}

extension Modifiers: Codable {
    public init(from decoder: Decoder) throws {
        var c = try decoder.unkeyedContainer()
        var result: Modifiers = []
        while !c.isAtEnd {
            let name = try c.decode(String.self)
            guard let m = Self.named.first(where: { $0.1 == name })?.0 else {
                throw DecodingError.dataCorruptedError(in: c, debugDescription: "Unknown modifier \"\(name)\"")
            }
            result.insert(m)
        }
        self = result
    }

    public func encode(to encoder: Encoder) throws {
        var c = encoder.unkeyedContainer()
        for (m, name) in Self.named where contains(m) { try c.encode(name) }
    }
}

/// Where the pointer must be when the gesture happens. A binding for a place beats one for anywhere.
public enum Place: String, Codable, Sendable, CaseIterable {
    case anywhere
    /// The empty part of a window's title bar; the action applies to that window.
    case titleBar
    /// An app icon in the Dock; the action applies to that app.
    case dock
    case menuBar
    /// The front window is in full screen; the action applies to it.
    case fullScreen
}

/// A built-in trackpad haptic feedback preset for a binding. Nil on the binding means no feedback.
public enum HapticFeedback: String, Codable, Sendable, CaseIterable {
    case veryLight, light, strong, lightThenStrong, doubleStrong, doubleLight
    case springLight, springStrong, tripleStrong, tripleLight, light2
    case normalClick, forceClick, silentNormalClick, silentForceClick

    /// The MultitouchSupport actuation id for this preset (the numbering of the system's `__tpad_act_plist`).
    public var actuationID: Int32 {
        switch self {
        case .veryLight: 16
        case .light: 1
        case .strong: 2
        case .lightThenStrong: 3
        case .doubleStrong: 4
        case .doubleLight: 5
        case .springLight: 6
        case .springStrong: 7
        case .tripleStrong: 8
        case .tripleLight: 9
        case .light2: 10
        case .normalClick: 12
        case .forceClick: 13
        case .silentNormalClick: 14
        case .silentForceClick: 15
        }
    }

    /// The actuation ids to play in order. The system has direct presets for most of them; the "spring", "triple" and click styles without a native id are approximated with short repeated pulses
    /// of the closest native preset.
    public var actuationPulses: [Int32] {
        switch self {
        case .springStrong: [6, 2]
        case .tripleStrong: [2, 2, 2]
        case .tripleLight: [1, 1, 1]
        case .normalClick: [1]
        case .forceClick: [2]
        case .silentNormalClick: [15]
        case .light2: [1]
        default: [actuationID]
        }
    }
}

/// A gesture, the modifiers that must be held, the apps it is limited to, and what it does.
public struct Binding: Identifiable, Equatable, Codable, Sendable {
    public var id: UUID
    public var gesture: Gesture
    /// A chained step: this binding fires when `gesture` follows `after` without the fingers lifting.
    public var after: Gesture?
    public var modifiers: Modifiers
    /// Bundle identifiers. Empty means global.
    public var apps: [String]
    public var place: Place
    public var action: Action
    public var enabled: Bool
    /// Optional label shown in the editor.
    public var name: String?
    /// For sliding gestures: the pointer stays where it was while the finger slides.
    public var keepPointerStill: Bool
    /// The haptic feedback played when this binding fires; nil means none.
    public var haptic: HapticFeedback?

    public init(id: UUID = UUID(), gesture: Gesture, after: Gesture? = nil, modifiers: Modifiers = [], apps: [String] = [], place: Place = .anywhere,
                action: Action, enabled: Bool = true, name: String? = nil, keepPointerStill: Bool = true, haptic: HapticFeedback? = nil) {
        self.id = id
        self.gesture = gesture
        self.after = after
        self.modifiers = modifiers
        self.apps = apps
        self.place = place
        self.action = action
        self.enabled = enabled
        self.name = name
        self.keepPointerStill = keepPointerStill
        self.haptic = haptic
    }

    public var isGlobal: Bool { apps.isEmpty }

    private enum CodingKeys: String, CodingKey { case id, gesture, after, modifiers, apps, place, action, enabled, name, keepPointerStill, haptic }

    /// Lenient on optional fields so hand-written config stays short.
    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decodeIfPresent(UUID.self, forKey: .id) ?? UUID()
        gesture = try c.decode(Gesture.self, forKey: .gesture)
        after = try c.decodeIfPresent(Gesture.self, forKey: .after)
        modifiers = try c.decodeIfPresent(Modifiers.self, forKey: .modifiers) ?? []
        apps = try c.decodeIfPresent([String].self, forKey: .apps) ?? []
        place = try c.decodeIfPresent(Place.self, forKey: .place) ?? .anywhere
        action = try c.decode(Action.self, forKey: .action)
        enabled = try c.decodeIfPresent(Bool.self, forKey: .enabled) ?? true
        name = try c.decodeIfPresent(String.self, forKey: .name)
        keepPointerStill = try c.decodeIfPresent(Bool.self, forKey: .keepPointerStill) ?? true
        haptic = try c.decodeIfPresent(HapticFeedback.self, forKey: .haptic)
    }

    /// Writes `place` only when it is not `anywhere`, so most bindings in the file stay as they were.
    public func encode(to encoder: Encoder) throws {
        var c = encoder.container(keyedBy: CodingKeys.self)
        try c.encode(id, forKey: .id)
        try c.encode(gesture, forKey: .gesture)
        try c.encodeIfPresent(after, forKey: .after)
        try c.encode(modifiers, forKey: .modifiers)
        try c.encode(apps, forKey: .apps)
        if place != .anywhere { try c.encode(place, forKey: .place) }
        try c.encode(action, forKey: .action)
        try c.encode(enabled, forKey: .enabled)
        try c.encodeIfPresent(name, forKey: .name)
        if !keepPointerStill { try c.encode(false, forKey: .keepPointerStill) }
        try c.encodeIfPresent(haptic, forKey: .haptic)
    }
}
