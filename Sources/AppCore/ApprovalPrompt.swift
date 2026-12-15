// SPDX-License-Identifier: GPL-3.0-or-later

import Foundation
import Localization
import Model

/// The words of the dialog that asks before an action from outside the app may run.
public enum ApprovalPrompt {
    public static func title(count: Int) -> String {
        count == 1 ? L10n.t("Allow 1 action from the config file?") : L10n.t("Allow %d actions from the config file?", count)
    }

    public static var message: String {
        L10n.t("These actions came from the config file, not from this window. They can run commands or open things with OpenGestures’ permissions. Allow them only if you wrote or trust them.")
    }

    /// One block per binding with its complete action and scope, never shortened: Allow approves all of it.
    public static func details(_ bindings: [Binding]) -> String {
        bindings.map { b in
            let who = (b.modifiers.symbols.joined() + " " + b.gesture.title).trimmingCharacters(in: .whitespaces)
            let scope = b.apps.isEmpty ? "" : L10n.t(" in %@", visible(b.apps.joined(separator: ", ")))
            return "\(who)\(scope)\n\(full(b.action))"
        }.joined(separator: "\n\n")
    }

    private static func full(_ action: Action) -> String {
        switch action {
        case let .shellScript(s): L10n.t("Shell script:\n%@", visible(s))
        case let .appleScript(s): L10n.t("AppleScript:\n%@", visible(s))
        case let .shortcut(name): L10n.t("Shortcut “%@”", visible(name))
        case let .openFile(path): L10n.t("Open file %@", visible(path))
        case let .openURL(url): L10n.t("Open %@", visible(url))
        default: action.summary()
        }
    }

    /// Shows invisible characters (direction overrides, zero-width and other format or control characters, line
    /// and paragraph separators) as escapes like \u{202E}, so the text shown is the text that runs.
    static func visible(_ s: String) -> String {
        var out = ""
        for scalar in s.unicodeScalars {
            switch scalar.properties.generalCategory {
            case .control where scalar != "\n" && scalar != "\t", .format, .lineSeparator, .paragraphSeparator:
                let hex = String(scalar.value, radix: 16, uppercase: true)
                out += "\\u{\(String(repeating: "0", count: max(0, 4 - hex.count)) + hex)}"
            default:
                out.unicodeScalars.append(scalar)
            }
        }
        return out
    }
}
