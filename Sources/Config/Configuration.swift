// SPDX-License-Identifier: GPL-3.0-or-later

import Foundation
import Localization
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
    /// A small label near the pointer names the action that ran.
    public var showFeedback: Bool
    /// Taps are ignored for a moment after a key press, so a resting hand does not fire them while typing.
    public var ignoreTapsWhileTyping: Bool
    /// The language of the app's interface. `.system` follows the Mac's preferred languages.
    public var language: AppLanguage

    public init(enabled: Bool = true, showMenuBarIcon: Bool = true, launchAtLogin: Bool = false, sensitivity: Double = 0.65,
                cornerSize: Double = 0.10, blockAppResponses: Bool = true, checkForUpdates: Bool = true, alwaysShowDetails: Bool = false,
                showFeedback: Bool = false, ignoreTapsWhileTyping: Bool = true, language: AppLanguage = .system) {
        self.enabled = enabled
        self.showMenuBarIcon = showMenuBarIcon
        self.launchAtLogin = launchAtLogin
        self.sensitivity = sensitivity
        self.cornerSize = cornerSize
        self.blockAppResponses = blockAppResponses
        self.checkForUpdates = checkForUpdates
        self.alwaysShowDetails = alwaysShowDetails
        self.showFeedback = showFeedback
        self.ignoreTapsWhileTyping = ignoreTapsWhileTyping
        self.language = language
    }

    public static let cornerSizes = 0.05...0.20

    private enum CodingKeys: String, CodingKey {
        case enabled, showMenuBarIcon, launchAtLogin, sensitivity, cornerSize, blockAppResponses, checkForUpdates, alwaysShowDetails, showFeedback, ignoreTapsWhileTyping, language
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
        showFeedback = try c.decodeIfPresent(Bool.self, forKey: .showFeedback) ?? d.showFeedback
        ignoreTapsWhileTyping = try c.decodeIfPresent(Bool.self, forKey: .ignoreTapsWhileTyping) ?? d.ignoreTapsWhileTyping
        language = (try? c.decodeIfPresent(AppLanguage.self, forKey: .language)) ?? d.language
    }
}

public struct Configuration: Codable, Equatable, Sendable {
    /// 2: places, chains, new gestures and actions, `offered`.
    public static let currentVersion = 2

    public var version: Int
    public var settings: Settings
    public var bindings: [Binding]
    /// Shipped bindings this config has already been offered (nil in configs written before 1.0).
    public var offered: [UUID]?

    public init(version: Int = Configuration.currentVersion, settings: Settings = Settings(), bindings: [Binding] = [],
                offered: [UUID]? = nil) {
        self.version = version
        self.settings = settings
        self.bindings = bindings
        self.offered = offered
    }

    private enum CodingKeys: String, CodingKey { case version, settings, bindings, offered }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        version = try c.decodeIfPresent(Int.self, forKey: .version) ?? 1
        settings = try c.decodeIfPresent(Settings.self, forKey: .settings) ?? Settings()
        bindings = try c.decodeIfPresent([Binding].self, forKey: .bindings) ?? []
        offered = try c.decodeIfPresent([UUID].self, forKey: .offered)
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
        // 1 -> 2 adds only optional fields; new presets are added by `addingNewPresets` when the app loads it.
        config.version = currentVersion
        return config
    }

    /// A fresh install: every preset, ideas switched off.
    public static let `default` = Configuration(settings: Settings(launchAtLogin: true, sensitivity: 0.65),
                                                bindings: Preset.catalog.map(\.binding), offered: Preset.catalog.map(\.binding.id))
}
