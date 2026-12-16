// SPDX-License-Identifier: GPL-3.0-or-later

import Foundation

/// The settings window is shown by a short-lived helper process: one `OpenGestures --settings-helper` per window,
/// gone when the window closes. SwiftUI and the Metal resources a window pulls in stay with the process, so
/// keeping them in a helper leaves the menu bar app itself small.
enum SettingsHelper {
    static let parameter = "--settings-helper"
    static let paneParameter = "--settings-pane"
    /// Sent by the main app to a helper that is already up, to switch it to another pane.
    static let paneNotification = Notification.Name("io.github.01wil.OpenGestures.settingsPane")

    /// True in the helper process.
    static var isActive: Bool { CommandLine.arguments.contains(parameter) }

    /// The pane the main app asked for, from `--settings-pane <raw value>`; nil for the default.
    static var initialPane: Pane? {
        let arguments = CommandLine.arguments
        guard let index = arguments.firstIndex(of: paneParameter), arguments.indices.contains(index + 1) else { return nil }
        return Pane(rawValue: arguments[index + 1])
    }
}
