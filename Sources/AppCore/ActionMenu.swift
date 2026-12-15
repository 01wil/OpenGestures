// SPDX-License-Identifier: GPL-3.0-or-later

import Localization
import Model

/// Every action the editor offers, grouped the way its menu shows them. Actions that need more input (a shortcut,
/// an app, a script) appear once, with an empty payload the editor then asks for.
public enum ActionMenu {
    public struct Section: Sendable {
        public var title: String
        public var items: [(title: String, action: Action)]
    }

    /// Built on every read so a language change is picked up without a relaunch.
    public static var sections: [Section] {
        [
            Section(title: L10n.t("Windows"), items: [
                (L10n.t("Previous window"), .previousWindow), (L10n.t("Next window"), .nextWindow),
                (WindowCommand.previousApp.title, .window(.previousApp)),
                (L10n.t("Move window to previous display"), .previousDisplay), (L10n.t("Move window to next display"), .nextDisplay),
            ] + [WindowCommand.minimize, .restoreOrMinimize, .fullScreen, .exitFullScreen, .close].map { ($0.title, .window($0)) }),
            Section(title: L10n.t("Window layout"), items: WindowLayout.allCases.map { ($0.title, .windowLayout($0)) }),
            Section(title: L10n.t("Apps"), items: [WindowCommand.hideApp, .hideOthers, .quitApp, .showAppWindows, .bringAppForward]
                .map { ($0.title, .window($0)) } + [(L10n.t("Open app…"), .openApp(bundleID: ""))]),
            Section(title: L10n.t("Media"), items: [SystemKey.playPause, .nextTrack, .previousTrack, .volumeUp, .volumeDown, .mute,
                                                     .brightnessUp, .brightnessDown].map { ($0.title, .systemKey($0)) }
                + [(L10n.t("Volume (slide)"), .adjust(.volume)), (L10n.t("Brightness (slide)"), .adjust(.brightness))]),
            Section(title: L10n.t("System"), items: [SystemKey.missionControl, .appExpose, .showDesktop, .desktopLeft, .desktopRight, .launchpad, .screenshot,
                                                      .screenshotSelection, .lockScreen, .sleep].map { ($0.title, .systemKey($0)) }),
            Section(title: L10n.t("Mouse"), items: MouseButton.allCases.map { ($0.title, .mouseClick($0)) }
                + [(L10n.t("Move pointer to next display"), .cursorToNextDisplay)]),
            Section(title: L10n.t("Keyboard, web and scripts"), items: [
                (L10n.t("Keyboard shortcut…"), .keyboardShortcut(KeyCombo(key: ""))), (L10n.t("Open URL…"), .openURL("")),
                (L10n.t("Open file…"), .openFile(path: "")), (L10n.t("Run a Shortcut…"), .shortcut(name: "")),
                (L10n.t("Shell script…"), .shellScript("")), (L10n.t("AppleScript…"), .appleScript("")),
            ]),
        ]
    }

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
