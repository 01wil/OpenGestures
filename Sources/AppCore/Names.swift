// SPDX-License-Identifier: GPL-3.0-or-later

import Actions
import Foundation
import Localization
import Model

extension Gesture {
    public var title: String {
        switch self {
        case let .swipe(n, d): L10n.t("%d-finger swipe %@", n, L10n.t(d.rawValue))
        case let .tap(n): L10n.t("%d-finger tap", n)
        case let .doubleTap(n): L10n.t("%d-finger double tap", n)
        case let .hold(n): L10n.t("%d-finger hold", n)
        case let .click(n): L10n.t("%d-finger click", n)
        case let .forceSwipe(n, d): L10n.t("%d-finger force swipe %@", n, L10n.t(d.rawValue))
        case let .pinch(n, d): d == .pinchIn ? L10n.t("%d-finger pinch in", n) : L10n.t("%d-finger pinch out", n)
        case let .rotate(r): r == .clockwise ? L10n.t("Rotate clockwise") : L10n.t("Rotate counterclockwise")
        case let .tipTap(s, r): r == 1 ? L10n.t("TipTap %@", L10n.t(s.rawValue)) : L10n.t("%d-finger TipTap %@", r, L10n.t(s.rawValue))
        case let .edgeSwipe(e): L10n.t("Swipe in from %@ edge", L10n.t(e.rawValue))
        case let .cornerTap(c): L10n.t("Tap %@ corner", c.title)
        case let .edgeSlide(e): L10n.t("Slide along %@ edge", L10n.t(e.rawValue))
        case let .forceClick(n): L10n.t("%d-finger force click", n)
        case let .cornerForceClick(c): L10n.t("Force click %@ corner", c.title)
        }
    }

    public var symbolName: String {
        switch self {
        case let .swipe(_, d): "arrow.\(d.rawValue)"
        case .tap, .doubleTap, .click: "hand.tap"
        case .hold: "hand.raised"
        case let .forceSwipe(_, d): "arrow.\(d.rawValue).circle"
        case let .pinch(_, d): d == .pinchIn ? "arrow.down.right.and.arrow.up.left" : "arrow.up.left.and.arrow.down.right"
        case let .rotate(r): r == .clockwise ? "arrow.clockwise" : "arrow.counterclockwise"
        case .tipTap: "hand.point.up.left"
        case let .edgeSwipe(e): "rectangle.\(e.rawValue)half.inset.filled"
        case let .cornerTap(c): "rectangle.inset.\(c.rawValue).filled"
        case let .edgeSlide(e): e == .left || e == .right ? "slider.vertical.3" : "slider.horizontal.3"
        case .forceClick: "hand.tap.fill"
        case let .cornerForceClick(c): "rectangle.inset.\(c.rawValue).filled"
        }
    }
}



extension KeyCombo {
    private static let keySymbols: [String: String] = [
        "return": "↩", "tab": "⇥", "space": "Space", "escape": "⎋", "delete": "⌫", "forwarddelete": "⌦",
        "left": "←", "right": "→", "up": "↑", "down": "↓", "home": "↖", "end": "↘", "pageup": "⇞", "pagedown": "⇟",
    ]

    public var display: String {
        let k = key.lowercased()
        let name = Self.keySymbols[k] ?? (k.count > 1 ? k.uppercased() : key.uppercased())
        return modifiers.symbols.joined() + name
    }

    /// From a key-down event; nil when the key cannot be written to the config file.
    public init?(keyCode: UInt16, characters: String, modifiers: Modifiers) {
        if let name = KeyMap.named.first(where: { $0.value == keyCode })?.key {
            self.init(key: name, modifiers: modifiers)
        } else if characters.count == 1, let ch = characters.first, ch.isASCII, !ch.isWhitespace, !ch.isNewline {
            self.init(key: characters.lowercased(), modifiers: modifiers)
        } else {
            return nil
        }
    }
}

public enum ActionGroup: String, CaseIterable, Sendable {
    case windows, keyboard, appsAndFiles, scripts, mediaAndSystem, mouse

    public var title: String {
        switch self {
        case .windows: L10n.t("Windows")
        case .keyboard: L10n.t("Keyboard")
        case .appsAndFiles: L10n.t("Apps & files")
        case .scripts: L10n.t("Scripts & Shortcuts")
        case .mediaAndSystem: L10n.t("Media & system")
        case .mouse: L10n.t("Mouse")
        }
    }
}

/// Action cases without their payload, for pickers.
public enum ActionKind: String, CaseIterable, Sendable {
    case previousWindow, nextWindow, previousDisplay, nextDisplay, windowLayout, window
    case keyboardShortcut
    case openApp, openURL, openFile
    case shellScript, appleScript, shortcut
    case systemKey, adjust
    case mouseClick, cursorToNextDisplay

    public var group: ActionGroup {
        switch self {
        case .previousWindow, .nextWindow, .previousDisplay, .nextDisplay, .windowLayout, .window: .windows
        case .keyboardShortcut: .keyboard
        case .openApp, .openURL, .openFile: .appsAndFiles
        case .shellScript, .appleScript, .shortcut: .scripts
        case .systemKey, .adjust: .mediaAndSystem
        case .mouseClick, .cursorToNextDisplay: .mouse
        }
    }

    public var title: String {
        switch self {
        case .previousWindow: L10n.t("Previous window")
        case .nextWindow: L10n.t("Next window")
        case .previousDisplay: L10n.t("Move window to previous display")
        case .nextDisplay: L10n.t("Move window to next display")
        case .windowLayout: L10n.t("Window layout")
        case .window: L10n.t("Window or app command")
        case .keyboardShortcut: L10n.t("Keyboard shortcut")
        case .openApp: L10n.t("Open app")
        case .openURL: L10n.t("Open URL")
        case .openFile: L10n.t("Open file")
        case .shellScript: L10n.t("Shell script")
        case .appleScript: L10n.t("AppleScript")
        case .shortcut: L10n.t("Shortcut")
        case .systemKey: L10n.t("Media or system key")
        case .adjust: L10n.t("Volume or brightness (slide)")
        case .mouseClick: L10n.t("Click")
        case .cursorToNextDisplay: L10n.t("Move pointer to next display")
        }
    }

    public var defaultAction: Action {
        switch self {
        case .previousWindow: .previousWindow
        case .nextWindow: .nextWindow
        case .previousDisplay: .previousDisplay
        case .nextDisplay: .nextDisplay
        case .windowLayout: .windowLayout(.maximize)
        case .window: .window(.minimize)
        case .keyboardShortcut: .keyboardShortcut(KeyCombo(key: ""))
        case .openApp: .openApp(bundleID: "")
        case .openURL: .openURL("")
        case .openFile: .openFile(path: "")
        case .shellScript: .shellScript("")
        case .appleScript: .appleScript("")
        case .shortcut: .shortcut(name: "")
        case .systemKey: .systemKey(.playPause)
        case .adjust: .adjust(.volume)
        case .mouseClick: .mouseClick(.left)
        case .cursorToNextDisplay: .cursorToNextDisplay
        }
    }
}

extension Action {
    public var kind: ActionKind {
        switch self {
        case .keyboardShortcut: .keyboardShortcut
        case .openApp: .openApp
        case .openURL: .openURL
        case .openFile: .openFile
        case .shellScript: .shellScript
        case .appleScript: .appleScript
        case .shortcut: .shortcut
        case .systemKey, .playback: .systemKey
        case .mouseClick: .mouseClick
        case .previousWindow: .previousWindow
        case .nextWindow: .nextWindow
        case .previousDisplay: .previousDisplay
        case .nextDisplay: .nextDisplay
        case .cursorToNextDisplay: .cursorToNextDisplay
        case .windowLayout: .windowLayout
        case .window: .window
        case .adjust: .adjust
        }
    }

    /// One line for a binding row. `appName` turns a bundle identifier into a display name.
    public func summary(appName: (String) -> String? = { _ in nil }) -> String {
        switch self {
        case let .keyboardShortcut(k): L10n.t("Press %@", k.display)
        case let .openApp(id): L10n.t("Open %@", appName(id) ?? id)
        case let .openURL(s): L10n.t("Open %@", s)
        case let .openFile(p): L10n.t("Open %@", (p as NSString).abbreviatingWithTildeInPath)
        case .shellScript: L10n.t("Run shell script")
        case .appleScript: L10n.t("Run AppleScript")
        case let .shortcut(name): L10n.t("Run shortcut “%@”", name)
        case let .systemKey(k): k.title
        case let .playback(k, app): L10n.t("%@ in %@", k.title, appName(app) ?? Playback.apps.first { $0.id == app }?.name ?? app)
        case let .mouseClick(b): b.title
        case let .windowLayout(l): l.title
        case let .window(w): w.title
        case let .adjust(t): L10n.t("Adjust %@", L10n.t(t.rawValue))
        default: kind.title
        }
    }
}

extension SystemKey {
    public var title: String {
        switch self {
        case .playPause: L10n.t("Play or pause")
        case .nextTrack: L10n.t("Next track")
        case .previousTrack: L10n.t("Previous track")
        case .volumeUp: L10n.t("Volume up")
        case .volumeDown: L10n.t("Volume down")
        case .mute: L10n.t("Mute")
        case .brightnessUp: L10n.t("Brightness up")
        case .brightnessDown: L10n.t("Brightness down")
        case .missionControl: L10n.t("Mission Control")
        case .appExpose: L10n.t("App Exposé")
        case .launchpad: L10n.t("Launchpad")
        case .showDesktop: L10n.t("Show desktop")
        case .lockScreen: L10n.t("Lock screen")
        case .sleep: L10n.t("Sleep")
        case .screenshot: L10n.t("Screenshot")
        case .screenshotSelection: L10n.t("Screenshot of a selection")
        case .desktopLeft: L10n.t("Desktop on the left")
        case .desktopRight: L10n.t("Desktop on the right")
        }
    }
}

extension WindowCommand {
    public var title: String {
        switch self {
        case .minimize: L10n.t("Minimize")
        case .restoreOrMinimize: L10n.t("Restore size, or minimize")
        case .close: L10n.t("Close window")
        case .fullScreen: L10n.t("Full screen")
        case .exitFullScreen: L10n.t("Leave full screen")
        case .hideApp: L10n.t("Hide app")
        case .hideOthers: L10n.t("Hide other apps")
        case .quitApp: L10n.t("Quit app")
        case .previousApp: L10n.t("Switch to previous app")
        case .showAppWindows: L10n.t("Show the app’s windows")
        case .bringAppForward: L10n.t("Bring all the app’s windows forward")
        }
    }
}

extension WindowLayout {
    public var title: String {
        switch self {
        case .maximize: L10n.t("Maximize")
        case .center: L10n.t("Center")
        case .leftHalf: L10n.t("Left half")
        case .rightHalf: L10n.t("Right half")
        case .topHalf: L10n.t("Top half")
        case .bottomHalf: L10n.t("Bottom half")
        case .topLeft: L10n.t("Top-left quarter")
        case .topRight: L10n.t("Top-right quarter")
        case .bottomLeft: L10n.t("Bottom-left quarter")
        case .bottomRight: L10n.t("Bottom-right quarter")
        }
    }
}

extension MouseButton {
    /// A button with its click, for action names and menus.
    public var title: String {
        switch self {
        case .left: L10n.t("Left click")
        case .right: L10n.t("Right click")
        case .middle: L10n.t("Middle click")
        }
    }
}

extension ActionError {
    /// The case name alone: safe to log publicly, unlike `message`, which can quote scripts, URLs and stderr.
    public var kind: String {
        switch self {
        case .unknownKey: "unknownKey"
        case .invalidURL: "invalidURL"
        case .appNotFound: "appNotFound"
        case .scriptFailed: "scriptFailed"
        case .timedOut: "timedOut"
        case .launchFailed: "launchFailed"
        case .notDiscrete: "notDiscrete"
        case .failed: "failed"
        }
    }

    public var message: String {
        switch self {
        case let .unknownKey(k): L10n.t("Unknown key “%@” in a keyboard shortcut.", k)
        case let .invalidURL(s): L10n.t("“%@” is not a valid URL.", s)
        case let .appNotFound(id): L10n.t("Can’t find the app “%@”.", id)
        case let .scriptFailed(m): L10n.t("A script failed: %@", m)
        case .timedOut: L10n.t("A script ran too long and was stopped.")
        case let .launchFailed(m): L10n.t("Couldn’t start a script: %@", m)
        case .notDiscrete: L10n.t("Adjusting a value needs a sliding gesture.")
        case let .failed(m): m
        }
    }
}

extension Action {
    /// What the editor saves: text fields trimmed, and a URL typed without a scheme opened over https.
    public var normalized: Action {
        func trim(_ s: String) -> String { s.trimmingCharacters(in: .whitespacesAndNewlines) }
        switch self {
        case let .openURL(s):
            let s = trim(s)
            guard !s.isEmpty, URL(string: s)?.scheme == nil, !s.contains(where: \.isWhitespace) else { return .openURL(s) }
            return .openURL("https://" + s)
        case let .shortcut(n): return .shortcut(name: trim(n))
        case let .openApp(id): return .openApp(bundleID: trim(id))
        default: return self
        }
    }

    /// Why the editor cannot save this action yet, as an inline hint; nil when every required field is filled.
    public var missingField: String? {
        func empty(_ s: String) -> Bool { s.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }
        switch normalized {
        case let .keyboardShortcut(k): return empty(k.key) ? L10n.t("Record a shortcut") : nil
        case let .openApp(id): return empty(id) ? L10n.t("Choose an app") : nil
        case let .openURL(s):
            if s.isEmpty { return L10n.t("Enter a URL") }
            return URL(string: s)?.scheme != nil && !s.contains(where: \.isWhitespace) ? nil : L10n.t("Enter a valid URL, e.g. https://example.com")
        case let .openFile(p): return empty(p) ? L10n.t("Choose a file") : nil
        case let .shellScript(s), let .appleScript(s): return empty(s) ? L10n.t("Enter a script") : nil
        case let .shortcut(n): return empty(n) ? L10n.t("Enter the shortcut’s name") : nil
        default: return nil
        }
    }
}
