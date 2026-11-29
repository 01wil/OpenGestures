// SPDX-License-Identifier: GPL-3.0-or-later

import Foundation
import Model

/// The bindings OpenGestures ships, grouped by purpose. Some are ideas: set up, switched off. Ideas that use the
/// same trigger are alternatives; turning one on offers to turn the others off.
public struct Preset: Sendable {
    public enum Group: String, Sendable, CaseIterable {
        case switching, titleBar, fullScreen, layout, clicks, music, tabs, levels, screenshots, system, dock, menuBar
    }

    public var binding: Binding
    public var group: Group
    /// Presets with the same alternative name share a trigger.
    public var alternative: String?
}

extension Preset {
    private static func id(_ n: Int) -> UUID { UUID(uuidString: String(format: "0FE5E700-0000-4000-8000-%012d", n))! }

    private static func p(_ n: Int, _ group: Group, _ gesture: Gesture, after: Gesture? = nil, _ mods: Modifiers = [],
                          place: Place = .anywhere, apps: [String] = [], do action: Action, on: Bool = true, alt: String? = nil,
                          name: String? = nil) -> Preset {
        Preset(binding: Binding(id: id(n), gesture: gesture, after: after, modifiers: mods, apps: apps, place: place, action: action,
                                enabled: on, name: name),
               group: group, alternative: alt)
    }

    /// The 0.1 defaults kept their ids, so existing configs recognise them.
    private static func legacy(_ uuid: String, _ group: Group, _ gesture: Gesture, _ mods: Modifiers = [], do action: Action,
                               on: Bool = true, alt: String? = nil) -> Preset {
        Preset(binding: Binding(id: UUID(uuidString: uuid)!, gesture: gesture, modifiers: mods, action: action, enabled: on),
               group: group, alternative: alt)
    }

    static let legacyIDs: Set<UUID> = Set([
        "0F1E2D3C-0001-4000-8000-000000000001", "0F1E2D3C-0002-4000-8000-000000000002", "0F1E2D3C-0003-4000-8000-000000000003",
        "0F1E2D3C-0004-4000-8000-000000000004", "6349CB89-9A09-4589-864E-A2FA5024B2CF", "B0B37239-E0BC-4BA1-A4E4-2F9798C17D7F",
        "38FE07E9-9CC1-49B7-92F2-06E9729CD628", "FE46E500-D1E8-45C3-876B-BF390E278544", "9EB22F46-DC30-499E-B4DB-A6B3F0C6034C",
        "5323397C-6E81-4CE7-B925-1430D143D0D5", "04B9F741-B0A1-4196-B206-AA15C09E9913", "C5BA5ADD-6FCC-4B8D-85BA-ED3F353B77FC",
    ].map { UUID(uuidString: $0)! })

    /// Browsers that switch tabs with Control-Tab, for the tab gestures.
    public static let browsers = [
        "com.apple.Safari", "com.google.Chrome", "org.mozilla.firefox", "company.thebrowser.Browser", "com.microsoft.edgemac",
        "com.brave.Browser", "com.kagi.kagimacOS", "app.zen-browser.zen", "com.vivaldi.Vivaldi", "com.operasoftware.Opera",
    ]

    public static let catalog: [Preset] = {
        let l4 = Gesture.swipe(fingers: 4, direction: .left), r4 = Gesture.swipe(fingers: 4, direction: .right)
        let l5 = Gesture.swipe(fingers: 5, direction: .left), r5 = Gesture.swipe(fingers: 5, direction: .right)
        let l2 = Gesture.swipe(fingers: 2, direction: .left), r2 = Gesture.swipe(fingers: 2, direction: .right)
        let u2 = Gesture.swipe(fingers: 2, direction: .up), d2 = Gesture.swipe(fingers: 2, direction: .down)
        let u5 = Gesture.swipe(fingers: 5, direction: .up), d5 = Gesture.swipe(fingers: 5, direction: .down)
        func key(_ k: String, _ m: Modifiers) -> Action { .keyboardShortcut(KeyCombo(key: k, modifiers: m)) }
        let music = "com.apple.Music"
        return [
            // Like paging: swiping right brings back the previous window, left goes on to the next.
            legacy("0F1E2D3C-0001-4000-8000-000000000001", .switching, r4, do: .previousWindow),
            legacy("0F1E2D3C-0002-4000-8000-000000000002", .switching, l4, do: .nextWindow),
            legacy("0F1E2D3C-0003-4000-8000-000000000003", .switching, l4, .command, do: .previousDisplay),
            legacy("0F1E2D3C-0004-4000-8000-000000000004", .switching, r4, .command, do: .nextDisplay),
            p(1, .switching, .forceClick(fingers: 3), do: .window(.previousApp), on: false),

            p(10, .titleBar, l2, place: .titleBar, do: .windowLayout(.leftHalf)),
            p(11, .titleBar, r2, place: .titleBar, do: .windowLayout(.rightHalf)),
            p(12, .titleBar, u2, place: .titleBar, do: .windowLayout(.maximize)),
            p(13, .titleBar, d2, place: .titleBar, do: .window(.restoreOrMinimize)),
            p(14, .titleBar, u2, after: l2, place: .titleBar, do: .windowLayout(.topLeft)),
            p(15, .titleBar, d2, after: l2, place: .titleBar, do: .windowLayout(.bottomLeft)),
            p(16, .titleBar, u2, after: r2, place: .titleBar, do: .windowLayout(.topRight)),
            p(17, .titleBar, d2, after: r2, place: .titleBar, do: .windowLayout(.bottomRight)),
            p(18, .titleBar, .pinch(fingers: 2, direction: .pinchOut), place: .titleBar, do: .window(.fullScreen)),
            p(19, .titleBar, .pinch(fingers: 2, direction: .pinchIn), place: .titleBar, do: .window(.close), on: false),

            p(24, .fullScreen, .pinch(fingers: 2, direction: .pinchIn), place: .fullScreen, do: .window(.exitFullScreen)),
            // Like macOS's own swipe between desktops: swiping left reveals the one on the right.
            p(25, .fullScreen, l5, place: .fullScreen, do: .systemKey(.desktopRight)),
            p(26, .fullScreen, r5, place: .fullScreen, do: .systemKey(.desktopLeft)),

            legacy("B0B37239-E0BC-4BA1-A4E4-2F9798C17D7F", .layout, l5, do: .windowLayout(.leftHalf)),
            legacy("6349CB89-9A09-4589-864E-A2FA5024B2CF", .layout, r5, do: .windowLayout(.rightHalf)),
            p(20, .layout, u5, after: l5, do: .windowLayout(.topLeft)),
            p(21, .layout, d5, after: l5, do: .windowLayout(.bottomLeft)),
            p(22, .layout, u5, after: r5, do: .windowLayout(.topRight)),
            p(23, .layout, d5, after: r5, do: .windowLayout(.bottomRight)),
            legacy("38FE07E9-9CC1-49B7-92F2-06E9729CD628", .layout, .tap(fingers: 4), do: .windowLayout(.maximize)),
            legacy("FE46E500-D1E8-45C3-876B-BF390E278544", .layout, .tap(fingers: 5), do: .windowLayout(.center)),

            p(30, .clicks, .tap(fingers: 3), do: .mouseClick(.middle)),

            legacy("9EB22F46-DC30-499E-B4DB-A6B3F0C6034C", .music, .tipTap(side: .right), do: .playback(.nextTrack, app: music), on: false),
            legacy("5323397C-6E81-4CE7-B925-1430D143D0D5", .music, .tipTap(side: .left), do: .playback(.previousTrack, app: music), on: false),
            // Two fingers rest, a third taps: beside them to skip, between them to play or pause.
            p(42, .music, .tipTap(side: .left, resting: 2), do: .playback(.previousTrack, app: music)),
            p(43, .music, .tipTap(side: .right, resting: 2), do: .playback(.nextTrack, app: music)),
            p(44, .music, .tipTap(side: .middle, resting: 2), do: .playback(.playPause, app: music)),
            p(40, .music, .tap(fingers: 1), place: .menuBar, do: .playback(.playPause, app: music), on: false),
            p(41, .music, .cornerForceClick(corner: .bottomRight), do: .systemKey(.nextTrack), on: false),

            p(50, .tabs, .tipTap(side: .right), apps: browsers, do: key("tab", .control), name: "Next tab"),
            p(51, .tabs, .tipTap(side: .left), apps: browsers, do: key("tab", [.control, .shift]), name: "Previous tab"),
            p(52, .tabs, .swipe(fingers: 3, direction: .down), do: key("w", .command), on: false, name: "Close tab"),
            p(53, .tabs, .swipe(fingers: 3, direction: .up), do: key("t", [.command, .shift]), on: false, name: "Reopen closed tab"),

            legacy("04B9F741-B0A1-4196-B206-AA15C09E9913", .levels, .edgeSlide(edge: .right), do: .adjust(.volume)),
            legacy("C5BA5ADD-6FCC-4B8D-85BA-ED3F353B77FC", .levels, .edgeSlide(edge: .left), do: .adjust(.brightness)),

            p(60, .screenshots, .click(fingers: 5), do: .systemKey(.screenshot)),
            p(61, .screenshots, .forceClick(fingers: 5), do: .systemKey(.screenshotSelection)),
            p(62, .screenshots, .doubleTap(fingers: 4), do: .systemKey(.screenshot), on: false),

            p(70, .system, .cornerForceClick(corner: .topRight), do: .systemKey(.lockScreen), on: false),
            p(71, .system, .cornerForceClick(corner: .topLeft), do: .systemKey(.sleep), on: false),

            p(80, .dock, u2, place: .dock, do: .window(.bringAppForward)),
            p(81, .dock, d2, place: .dock, do: .window(.hideApp)),
            p(82, .dock, .pinch(fingers: 2, direction: .pinchIn), place: .dock, do: .window(.quitApp)),

            p(90, .menuBar, l2, place: .menuBar, do: .previousWindow),
            p(91, .menuBar, r2, place: .menuBar, do: .nextWindow),
        ]
    }()

    public static func preset(for id: UUID) -> Preset? { byID[id] }

    /// The group a gesture belongs in: a shipped one's own, otherwise the one its place or action suggests. Nil for
    /// gestures that fit no group, such as a keyboard shortcut anywhere.
    public static func group(of b: Binding) -> Group? {
        if let preset = byID[b.id] { return preset.group }
        switch b.place {
        case .titleBar: return .titleBar
        case .dock: return .dock
        case .menuBar: return .menuBar
        case .fullScreen: return .fullScreen
        case .anywhere: break
        }
        switch b.action {
        case .previousWindow, .nextWindow, .previousDisplay, .nextDisplay, .cursorToNextDisplay, .window(.previousApp): return .switching
        case .window(.fullScreen), .window(.exitFullScreen): return .fullScreen
        case .windowLayout, .window: return .layout
        case .mouseClick: return .clicks
        case .playback, .systemKey(.playPause), .systemKey(.nextTrack), .systemKey(.previousTrack): return .music
        case .adjust, .systemKey(.volumeUp), .systemKey(.volumeDown), .systemKey(.mute),
             .systemKey(.brightnessUp), .systemKey(.brightnessDown): return .levels
        case .systemKey(.screenshot), .systemKey(.screenshotSelection): return .screenshots
        case .systemKey(.lockScreen), .systemKey(.sleep): return .system
        case .systemKey: return .switching
        default: return nil
        }
    }
    private static let byID = Dictionary(catalog.map { ($0.binding.id, $0) }, uniquingKeysWith: { a, _ in a })
}

extension Configuration {
    /// Adds every shipped binding this config has not been offered yet, switched off, so an update never
    /// changes what a gesture does. A binding the user deleted was offered and stays deleted.
    public func addingNewPresets() -> (config: Configuration, added: [Binding]) {
        var next = self
        next.version = Configuration.currentVersion
        var offered = Set(self.offered ?? Array(Preset.legacyIDs.union(bindings.map(\.id))))
        var added: [Binding] = []
        for preset in Preset.catalog where !offered.contains(preset.binding.id) {
            offered.insert(preset.binding.id)
            guard !bindings.contains(where: { $0.id == preset.binding.id }) else { continue }
            var b = preset.binding
            b.enabled = false
            added.append(b)
        }
        next.bindings += added
        next.offered = Preset.catalog.map(\.binding.id).filter(offered.contains) + offered.subtracting(Preset.catalog.map(\.binding.id)).sorted { $0.uuidString < $1.uuidString }
        return (next, added)
    }
}
