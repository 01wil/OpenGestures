// SPDX-License-Identifier: GPL-3.0-or-later

import Model

/// Every action the editor offers, grouped the way its menu shows them. Actions that need more input (a shortcut,
/// an app, a script) appear once, with an empty payload the editor then asks for.
public enum ActionMenu {
    public struct Section: Sendable {
        public var title: String
        public var items: [(title: String, action: Action)]
    }

    public static let sections: [Section] = [
        Section(title: "Windows", items: [
            ("Previous window", .previousWindow), ("Next window", .nextWindow),
            (WindowCommand.previousApp.title, .window(.previousApp)),
            ("Move window to previous display", .previousDisplay), ("Move window to next display", .nextDisplay),
        ] + [WindowCommand.minimize, .restoreOrMinimize, .fullScreen, .exitFullScreen, .close].map { ($0.title, .window($0)) }),
        Section(title: "Window layout", items: WindowLayout.allCases.map { ($0.title, .windowLayout($0)) }),
        Section(title: "Apps", items: [WindowCommand.hideApp, .hideOthers, .quitApp, .showAppWindows, .bringAppForward]
            .map { ($0.title, .window($0)) } + [("Open app…", .openApp(bundleID: ""))]),
        Section(title: "Media", items: [SystemKey.playPause, .nextTrack, .previousTrack, .volumeUp, .volumeDown, .mute,
                                         .brightnessUp, .brightnessDown].map { ($0.title, .systemKey($0)) }
            + [("Volume (slide)", .adjust(.volume)), ("Brightness (slide)", .adjust(.brightness))]),
        Section(title: "System", items: [SystemKey.missionControl, .appExpose, .showDesktop, .desktopLeft, .desktopRight, .launchpad, .screenshot,
                                          .screenshotSelection, .lockScreen, .sleep].map { ($0.title, .systemKey($0)) }),
        Section(title: "Mouse", items: MouseButton.allCases.map { ("\($0.rawValue.capitalized) click", .mouseClick($0)) }
            + [("Move pointer to next display", .cursorToNextDisplay)]),
        Section(title: "Keyboard, web and scripts", items: [
            ("Keyboard shortcut…", .keyboardShortcut(KeyCombo(key: ""))), ("Open URL…", .openURL("")),
            ("Open file…", .openFile(path: "")), ("Run a Shortcut…", .shortcut(name: "")),
            ("Shell script…", .shellScript("")), ("AppleScript…", .appleScript("")),
        ]),
    ]

    /// Whether `a` is the menu item `item`: same case, and for parameterless items the same value.
    public static func matches(_ a: Action, _ item: Action) -> Bool {
        switch (a, item) {
        case (.keyboardShortcut, .keyboardShortcut), (.openApp, .openApp), (.openURL, .openURL), (.openFile, .openFile),
             (.shortcut, .shortcut), (.shellScript, .shellScript), (.appleScript, .appleScript): true
        // Media sent to one app is still that media item.
        case let (.playback(k, _), .systemKey(i)): k == i
        default: a == item
        }
    }
}
