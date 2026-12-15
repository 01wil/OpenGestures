// SPDX-License-Identifier: GPL-3.0-or-later

/// A key plus modifiers, e.g. Cmd-Shift-T. `key` is a lowercase character ("t", "1", "[")
/// or a named key ("return", "tab", "space", "escape", "delete", "left", "right", "up", "down", "f1"..."f20").
public struct KeyCombo: Equatable, Codable, Sendable {
    public var key: String
    public var modifiers: Modifiers

    public init(key: String, modifiers: Modifiers = []) {
        self.key = key
        self.modifiers = modifiers
    }
}

public enum SystemKey: String, Codable, Sendable, CaseIterable {
    case playPause, nextTrack, previousTrack
    case volumeUp, volumeDown, mute
    case brightnessUp, brightnessDown
    case missionControl, appExpose, launchpad, showDesktop
    case lockScreen, sleep, screenshot, screenshotSelection
    /// The desktop (Space) to the left or right, with macOS's default Control-arrow shortcuts.
    case desktopLeft, desktopRight
}

/// Commands on a window or its app. The target is the window under the pointer for a title-bar gesture, the
/// app of the icon for a Dock gesture, otherwise the focused window and the front app.
public enum WindowCommand: String, Codable, Sendable, CaseIterable {
    case minimize
    /// Puts back a window OpenGestures arranged; minimizes any other.
    case restoreOrMinimize
    case close
    case fullScreen
    case exitFullScreen
    case hideApp
    case hideOthers
    case quitApp
    /// The app used before the front one.
    case previousApp
    /// App Exposé for the target app.
    case showAppWindows
    /// Unhide the target app, restore its minimized windows and bring them all to the front.
    case bringAppForward
}

public enum MouseButton: String, Codable, Sendable, CaseIterable {
    case left, right, middle
    /// Extra buttons, numbered as the mouse reports them (3 to 8).
    case button3, button4, button5, button6, button7, button8

    /// The button number the system uses for a mouse event.
    public var buttonNumber: Int {
        switch self {
        case .left: 0
        case .right: 1
        case .middle: 2
        case .button3: 3
        case .button4: 4
        case .button5: 5
        case .button6: 6
        case .button7: 7
        case .button8: 8
        }
    }

    /// A name for menus and action summaries.
    public var title: String {
        switch self {
        case .left: "Left"
        case .right: "Right"
        case .middle: "Middle"
        case .button3: "Button 3"
        case .button4: "Button 4"
        case .button5: "Button 5"
        case .button6: "Button 6"
        case .button7: "Button 7"
        case .button8: "Button 8"
        }
    }
}

public enum WindowLayout: String, Codable, Sendable, CaseIterable {
    case maximize, center
    case leftHalf, rightHalf, topHalf, bottomHalf
    case topLeft, topRight, bottomLeft, bottomRight
}

/// What a continuous gesture adjusts.
public enum AdjustTarget: String, Codable, Sendable, CaseIterable { case volume, brightness }

/// What a binding does. Encoded flat: {"type": "openApp", "bundleID": "com.apple.Safari"}.
public enum Action: Equatable, Sendable {
    case keyboardShortcut(KeyCombo)
    case openApp(bundleID: String)
    case openURL(String)
    case openFile(path: String)
    case shellScript(String)
    case appleScript(String)
    case shortcut(name: String)
    case systemKey(SystemKey)
    /// Play/pause, next or previous track sent to one app (Music, Spotify) instead of whatever played last.
    case playback(SystemKey, app: String)
    case mouseClick(MouseButton, modifiers: Modifiers = [])
    case previousWindow
    case nextWindow
    case previousDisplay
    case nextDisplay
    case cursorToNextDisplay
    case windowLayout(WindowLayout)
    case window(WindowCommand)
    /// Only meaningful for continuous gestures.
    case adjust(AdjustTarget)
}

extension Action: Codable {
    private enum Kind: String, Codable {
        case keyboardShortcut, openApp, openURL, openFile, shellScript, appleScript, shortcut, systemKey, playback,
             mouseClick, previousWindow, nextWindow, previousDisplay, nextDisplay, cursorToNextDisplay,
             windowLayout, window, adjust
    }

    private enum Keys: String, CodingKey {
        case type, key, modifiers, bundleID, url, path, script, name, button, layout, target, command
    }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: Keys.self)
        switch try c.decode(Kind.self, forKey: .type) {
        case .keyboardShortcut:
            self = .keyboardShortcut(KeyCombo(key: try c.decode(String.self, forKey: .key),
                                              modifiers: try c.decodeIfPresent(Modifiers.self, forKey: .modifiers) ?? []))
        case .openApp: self = .openApp(bundleID: try c.decode(String.self, forKey: .bundleID))
        case .openURL: self = .openURL(try c.decode(String.self, forKey: .url))
        case .openFile: self = .openFile(path: try c.decode(String.self, forKey: .path))
        case .shellScript: self = .shellScript(try c.decode(String.self, forKey: .script))
        case .appleScript: self = .appleScript(try c.decode(String.self, forKey: .script))
        case .shortcut: self = .shortcut(name: try c.decode(String.self, forKey: .name))
        case .systemKey: self = .systemKey(try c.decode(SystemKey.self, forKey: .key))
        case .playback: self = .playback(try c.decode(SystemKey.self, forKey: .key), app: try c.decode(String.self, forKey: .bundleID))
        case .mouseClick:
            self = .mouseClick(try c.decode(MouseButton.self, forKey: .button),
                               modifiers: try c.decodeIfPresent(Modifiers.self, forKey: .modifiers) ?? [])
        case .previousWindow: self = .previousWindow
        case .nextWindow: self = .nextWindow
        case .previousDisplay: self = .previousDisplay
        case .nextDisplay: self = .nextDisplay
        case .cursorToNextDisplay: self = .cursorToNextDisplay
        case .windowLayout: self = .windowLayout(try c.decode(WindowLayout.self, forKey: .layout))
        case .window: self = .window(try c.decode(WindowCommand.self, forKey: .command))
        case .adjust: self = .adjust(try c.decode(AdjustTarget.self, forKey: .target))
        }
    }

    public func encode(to encoder: Encoder) throws {
        var c = encoder.container(keyedBy: Keys.self)
        switch self {
        case let .keyboardShortcut(k):
            try c.encode(Kind.keyboardShortcut, forKey: .type)
            try c.encode(k.key, forKey: .key)
            try c.encode(k.modifiers, forKey: .modifiers)
        case let .openApp(id):
            try c.encode(Kind.openApp, forKey: .type)
            try c.encode(id, forKey: .bundleID)
        case let .openURL(u):
            try c.encode(Kind.openURL, forKey: .type)
            try c.encode(u, forKey: .url)
        case let .openFile(p):
            try c.encode(Kind.openFile, forKey: .type)
            try c.encode(p, forKey: .path)
        case let .shellScript(s):
            try c.encode(Kind.shellScript, forKey: .type)
            try c.encode(s, forKey: .script)
        case let .appleScript(s):
            try c.encode(Kind.appleScript, forKey: .type)
            try c.encode(s, forKey: .script)
        case let .shortcut(n):
            try c.encode(Kind.shortcut, forKey: .type)
            try c.encode(n, forKey: .name)
        case let .systemKey(k):
            try c.encode(Kind.systemKey, forKey: .type)
            try c.encode(k, forKey: .key)
        case let .playback(k, app):
            try c.encode(Kind.playback, forKey: .type)
            try c.encode(k, forKey: .key)
            try c.encode(app, forKey: .bundleID)
        case let .mouseClick(b, modifiers):
            try c.encode(Kind.mouseClick, forKey: .type)
            try c.encode(b, forKey: .button)
            if !modifiers.isEmpty { try c.encode(modifiers, forKey: .modifiers) }
        case .previousWindow: try c.encode(Kind.previousWindow, forKey: .type)
        case .nextWindow: try c.encode(Kind.nextWindow, forKey: .type)
        case .previousDisplay: try c.encode(Kind.previousDisplay, forKey: .type)
        case .nextDisplay: try c.encode(Kind.nextDisplay, forKey: .type)
        case .cursorToNextDisplay: try c.encode(Kind.cursorToNextDisplay, forKey: .type)
        case let .windowLayout(l):
            try c.encode(Kind.windowLayout, forKey: .type)
            try c.encode(l, forKey: .layout)
        case let .window(w):
            try c.encode(Kind.window, forKey: .type)
            try c.encode(w, forKey: .command)
        case let .adjust(t):
            try c.encode(Kind.adjust, forKey: .type)
            try c.encode(t, forKey: .target)
        }
    }
}
