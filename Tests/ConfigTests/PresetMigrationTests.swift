// SPDX-License-Identifier: GPL-3.0-or-later

import Foundation
import Model
import Testing
@testable import Config

@Suite struct PresetMigrationTests {
    /// A 0.1/0.2 config: the twelve old defaults, no `offered`.
    var old: Configuration {
        Configuration(version: 1, bindings: Preset.catalog.filter { Preset.legacyIDs.contains($0.binding.id) }.map(\.binding))
    }

    @Test func anUpdateAddsTheNewPresetsSwitchedOff() {
        let (c, added) = old.addingNewPresets()
        #expect(added.count == Preset.catalog.count - Preset.legacyIDs.count)
        #expect(added.allSatisfy { !$0.enabled })
        #expect(Set(c.offered ?? []) == Set(Preset.catalog.map(\.binding.id)))
        // What the user had is untouched and comes first.
        #expect(Array(c.bindings.prefix(old.bindings.count)) == old.bindings)
    }

    @Test func aDeletedOldDefaultStaysDeleted() {
        var config = old
        let gone = config.bindings.removeFirst().id
        let (c, _) = config.addingNewPresets()
        #expect(!c.bindings.contains { $0.id == gone })
    }

    @Test func aDeletedNewPresetStaysDeleted() {
        var (c, added) = old.addingNewPresets()
        c.bindings.removeAll { $0.id == added[0].id }
        let (again, more) = c.addingNewPresets()
        #expect(more.isEmpty)
        #expect(!again.bindings.contains { $0.id == added[0].id })
    }

    @Test func aFreshInstallHasNothingToAdd() {
        let (c, added) = Configuration.default.addingNewPresets()
        #expect(added.isEmpty)
        #expect(c == Configuration.default)
    }

    @Test func survivesAFileRoundTrip() throws {
        let (c, _) = old.addingNewPresets()
        let decoded = try Configuration.decode(try c.encoded())
        #expect(decoded == c)
        #expect(decoded.addingNewPresets().added.isEmpty)
    }

    @Test func userBindingsAreKeptAndNeverOffered() {
        var config = old
        let mine = Binding(gesture: .tap(fingers: 2), action: .nextWindow)
        config.bindings.append(mine)
        let (c, _) = config.addingNewPresets()
        #expect(c.bindings.contains(mine))
    }
}
