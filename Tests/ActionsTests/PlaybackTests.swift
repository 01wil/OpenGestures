// SPDX-License-Identifier: GPL-3.0-or-later

import CoreGraphics
import Testing
import Model
@testable import Actions

@Suite struct PlaybackTests {
    @Test func nextTrackGoesOnlyToARunningMusic() {
        let f = Fake()
        f.runner().run(.playback(.nextTrack, app: "com.apple.Music"))
        #expect(f.log == ["launch /usr/bin/osascript -e|if application id \"com.apple.Music\" is running then tell application id \"com.apple.Music\" to next track 30"])
    }

    @Test func playPauseMayOpenTheApp() {
        #expect(Playback.script(.playPause, app: "com.spotify.client") == "tell application id \"com.spotify.client\" to playpause")
    }

    @Test func anUnlistedAppRunsNoScript() {
        let f = Fake()
        f.runner().run(.playback(.nextTrack, app: "com.evil\" to do shell script \"rm"))
        #expect(f.log.isEmpty)
        #expect(f.errors.count == 1)
    }

    @Test func onlyTrackKeysAreSupported() {
        #expect(Playback.script(.volumeUp, app: "com.apple.Music") == nil)
        #expect(SystemKey.allCases.filter(Playback.supports) == [.playPause, .nextTrack, .previousTrack])
    }

    @Test func desktopKeysAreControlArrowsWithFn() {
        let f = Fake()
        f.runner().run(.systemKey(.desktopRight))
        let flags = CGEventFlags([.maskControl, .maskSecondaryFn]).rawValue
        #expect(f.log == ["key.124.\(flags).down", "key.124.\(flags).up"])
    }
}
