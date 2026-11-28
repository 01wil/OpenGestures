// SPDX-License-Identifier: GPL-3.0-or-later

import Foundation
import Model

public struct Settings: Codable, Equatable, Sendable {
    public var enabled: Bool
    public var showMenuBarIcon: Bool
    public var launchAtLogin: Bool
    /// 0...1, higher recognises gestures from smaller movements.
    public var sensitivity: Double
    /// Corner size for corner gestures, a fraction of the trackpad (0.05...0.20).
    public var cornerSize: Double
    /// Keep apps from also scrolling or swiping while a gesture of three or more fingers is on the trackpad.
    public var blockAppResponses: Bool
    /// Look for a new version once a day.
    public var checkForUpdates: Bool
    /// Open the editor with every detail shown instead of the sentence.
    public var alwaysShowDetails: Bool

    public init(enabled: Bool = true, showMenuBarIcon: Bool = true, launchAtLogin: Bool = false, sensitivity: Double = 0.5,
                cornerSize: Double = 0.10, blockAppResponses: Bool = true, checkForUpdates: Bool = true, alwaysShowDetails: Bool = false) {
        self.enabled = enabled
        self.showMenuBarIcon = showMenuBarIcon
        self.launchAtLogin = launchAtLogin
        self.sensitivity = sensitivity
        self.cornerSize = cornerSize
        self.blockAppResponses = blockAppResponses
        self.checkForUpdates = checkForUpdates
        self.alwaysShowDetails = alwaysShowDetails
    }

    public static let cornerSizes = 0.05...0.20

    private enum CodingKeys: String, CodingKey {
        case enabled, showMenuBarIcon, launchAtLogin, sensitivity, cornerSize, blockAppResponses, checkForUpdates, alwaysShowDetails
    }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        let d = Settings()
        enabled = try c.decodeIfPresent(Bool.self, forKey: .enabled) ?? d.enabled
        showMenuBarIcon = try c.decodeIfPresent(Bool.self, forKey: .showMenuBarIcon) ?? d.showMenuBarIcon
        launchAtLogin = try c.decodeIfPresent(Bool.self, forKey: .launchAtLogin) ?? d.launchAtLogin
        sensitivity = try c.decodeIfPresent(Double.self, forKey: .sensitivity) ?? d.sensitivity
        cornerSize = try c.decodeIfPresent(Double.self, forKey: .cornerSize) ?? d.cornerSize
        blockAppResponses = try c.decodeIfPresent(Bool.self, forKey: .blockAppResponses) ?? d.blockAppResponses
        checkForUpdates = try c.decodeIfPresent(Bool.self, forKey: .checkForUpdates) ?? d.checkForUpdates
        alwaysShowDetails = try c.decodeIfPresent(Bool.self, forKey: .alwaysShowDetails) ?? d.alwaysShowDetails
    }
}

public struct Configuration: Codable, Equatable, Sendable {
    public static let currentVersion = 1

    public var version: Int
    public var settings: Settings
    public var bindings: [Binding]

    public init(version: Int = Configuration.currentVersion, settings: Settings = Settings(), bindings: [Binding] = []) {
        self.version = version
        self.settings = settings
        self.bindings = bindings
    }

    private enum CodingKeys: String, CodingKey { case version, settings, bindings }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        version = try c.decodeIfPresent(Int.self, forKey: .version) ?? 1
        settings = try c.decodeIfPresent(Settings.self, forKey: .settings) ?? Settings()
        bindings = try c.decodeIfPresent([Binding].self, forKey: .bindings) ?? []
    }

    /// Stable, diff-friendly JSON for the config file.
    public func encoded() throws -> Data {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys, .withoutEscapingSlashes]
        return try encoder.encode(self) + Data("\n".utf8)
    }

    /// Decodes a config file, migrating older versions and rejecting newer ones.
    public static func decode(_ data: Data) throws -> Configuration {
        var config: Configuration
        do {
            config = try JSONDecoder().decode(Configuration.self, from: data)
        } catch let error as DecodingError {
            throw ConfigError.describing(error)
        }
        guard config.version <= currentVersion else {
            throw ConfigError.unsupportedVersion(found: config.version, supported: currentVersion)
        }
        // Migration hook: when the schema changes, upgrade `config` step by step here
        // (while config.version < currentVersion { ... }). Version 1 is the first schema.
        config.version = currentVersion
        return config
    }

    public static let `default` = Configuration(settings: Settings(launchAtLogin: true, sensitivity: 0.65), bindings: [
        Binding(id: UUID(uuidString: "0F1E2D3C-0001-4000-8000-000000000001")!, gesture: .swipe(fingers: 4, direction: .left),
                action: .previousWindow, name: "Previous window"),
        Binding(id: UUID(uuidString: "0F1E2D3C-0002-4000-8000-000000000002")!, gesture: .swipe(fingers: 4, direction: .right),
                action: .nextWindow, name: "Next window"),
        Binding(id: UUID(uuidString: "0F1E2D3C-0003-4000-8000-000000000003")!, gesture: .swipe(fingers: 4, direction: .left),
                modifiers: .command, action: .previousDisplay, name: "Move window to previous display"),
        Binding(id: UUID(uuidString: "0F1E2D3C-0004-4000-8000-000000000004")!, gesture: .swipe(fingers: 4, direction: .right),
                modifiers: .command, action: .nextDisplay, name: "Move window to next display"),
        Binding(id: UUID(uuidString: "6349CB89-9A09-4589-864E-A2FA5024B2CF")!, gesture: .swipe(fingers: 5, direction: .right),
                action: .windowLayout(.rightHalf)),
        Binding(id: UUID(uuidString: "B0B37239-E0BC-4BA1-A4E4-2F9798C17D7F")!, gesture: .swipe(fingers: 5, direction: .left),
                action: .windowLayout(.leftHalf)),
        Binding(id: UUID(uuidString: "38FE07E9-9CC1-49B7-92F2-06E9729CD628")!, gesture: .tap(fingers: 4),
                action: .windowLayout(.maximize)),
        Binding(id: UUID(uuidString: "FE46E500-D1E8-45C3-876B-BF390E278544")!, gesture: .tap(fingers: 5),
                action: .windowLayout(.center)),
        Binding(id: UUID(uuidString: "9EB22F46-DC30-499E-B4DB-A6B3F0C6034C")!, gesture: .tipTap(side: .right),
                action: .systemKey(.nextTrack)),
        Binding(id: UUID(uuidString: "5323397C-6E81-4CE7-B925-1430D143D0D5")!, gesture: .tipTap(side: .left),
                action: .systemKey(.previousTrack)),
        Binding(id: UUID(uuidString: "04B9F741-B0A1-4196-B206-AA15C09E9913")!, gesture: .edgeSlide(edge: .right),
                action: .adjust(.volume)),
        Binding(id: UUID(uuidString: "C5BA5ADD-6FCC-4B8D-85BA-ED3F353B77FC")!, gesture: .edgeSlide(edge: .left),
                action: .adjust(.brightness)),
    ])
}
