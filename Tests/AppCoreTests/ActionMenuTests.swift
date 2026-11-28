// SPDX-License-Identifier: GPL-3.0-or-later

import Model
import Testing
@testable import AppCore

@Suite struct ActionMenuTests {
    static let items = ActionMenu.sections.flatMap(\.items)

    @Test func everyKindOfActionIsOffered() {
        let kinds = Set(Self.items.map(\.action.kind))
        #expect(kinds == Set(ActionKind.allCases))
    }

    @Test func everyWindowCommandSystemKeyAndLayoutIsOffered() {
        for c in WindowCommand.allCases { #expect(Self.items.contains { $0.action == .window(c) }, "\(c)") }
        for k in SystemKey.allCases {
            #expect(Self.items.contains { $0.action == .systemKey(k) }, "\(k)")
        }
        for l in WindowLayout.allCases { #expect(Self.items.contains { $0.action == .windowLayout(l) }) }
    }

    @Test func itemsWithInputMatchAnyPayload() {
        #expect(ActionMenu.matches(.keyboardShortcut(KeyCombo(key: "t", modifiers: .command)), .keyboardShortcut(KeyCombo(key: ""))))
        #expect(!ActionMenu.matches(.windowLayout(.leftHalf), .windowLayout(.rightHalf)))
    }
}
