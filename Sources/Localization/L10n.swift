// SPDX-License-Identifier: GPL-3.0-or-later

import Foundation

/// Languages the app can speak. `.system` follows the system-wide preferred-language list.
public enum AppLanguage: String, Codable, CaseIterable, Sendable {
    case system
    case english = "en"
    case simplifiedChinese = "zh-Hans"

    /// The language's own name, never translated (so a lost reader can find their way back).
    public var title: String {
        switch self {
        case .system: L10n.t("Follow System")
        case .english: "English"
        case .simplifiedChinese: "简体中文"
        }
    }
}

/// One lookup table for the whole app: the English text is the key, and `Resources/Localizable.xcstrings`
/// holds the translations. English is also the fallback for any missing key.
public enum L10n {
    /// What the app is set to. Set by `AppModel.apply` from the saved setting before any UI is built.
    /// Defaults to English so unit tests and command-line use never depend on the tester's language.
    nonisolated(unsafe) public static var language: AppLanguage = .english

    /// "en" or "zh-Hans".
    public static var resolvedLanguage: String {
        switch language {
        case .english: "en"
        case .simplifiedChinese: "zh-Hans"
        case .system: systemLanguage
        }
    }

    /// The first supported language in the system's preferred-language list.
    public static var systemLanguage: String {
        for code in Locale.preferredLanguages {
            if code.hasPrefix("zh") { return "zh-Hans" }
            if code.hasPrefix("en") { return "en" }
        }
        return "en"
    }

    private static let chinese: Bundle? = Bundle.module
        .path(forResource: "zh-Hans", ofType: "lproj")
        .flatMap(Bundle.init(path:))

    /// The translation of `key` for `language`; `key` itself when there is none.
    public static func string(_ key: String, language: AppLanguage) -> String {
        let code = language == .system ? systemLanguage : language.rawValue
        guard code == "zh-Hans", let chinese else { return key }
        return chinese.localizedString(forKey: key, value: key, table: nil)
    }

    /// The translation of `key` in the current language; `key` itself when there is none.
    public static func t(_ key: String) -> String {
        string(key, language: language)
    }

    /// A `String(format:)` template translation. Pass arguments in the English order; a translation may
    /// reorder them with positional placeholders (`%1$@`, `%2$d`).
    public static func t(_ key: String, _ args: CVarArg...) -> String {
        String(format: t(key), arguments: args)
    }
}
