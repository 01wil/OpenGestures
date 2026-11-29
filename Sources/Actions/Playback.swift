// SPDX-License-Identifier: GPL-3.0-or-later

import Model

/// Playback commands sent to one app with AppleScript, so they reach it even when a browser video played last
/// and the media keys would go there. Only apps listed here, with fixed scripts: nothing from the config file
/// ends up in a script.
public enum Playback {
    /// Bundle identifier and name, in menu order.
    public static let apps: [(id: String, name: String)] = [("com.apple.Music", "Music"), ("com.spotify.client", "Spotify")]

    public static func supports(_ key: SystemKey) -> Bool { [.playPause, .nextTrack, .previousTrack].contains(key) }

    /// Next and previous only act on a running app; play/pause opens it, as the Play key would.
    public static func script(_ key: SystemKey, app: String) -> String? {
        guard apps.contains(where: { $0.id == app }) else { return nil }
        let command: String
        switch key {
        case .playPause: return "tell application id \"\(app)\" to playpause"
        case .nextTrack: command = "next track"
        case .previousTrack: command = "previous track"
        default: return nil
        }
        return "if application id \"\(app)\" is running then tell application id \"\(app)\" to \(command)"
    }
}
