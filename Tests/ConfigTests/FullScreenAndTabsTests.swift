// SPDX-License-Identifier: GPL-3.0-or-later

import Testing
import Model
@testable import Config

/// The shipped full-screen, TipTap and tab gestures resolve the way their notes in the app describe.
@Suite struct FullScreenAndTabsTests {
    let defaults = Preset.catalog.map(\.binding)

    func action(_ g: Gesture, app: String? = nil, places: Set<Place> = []) -> Action? {
        BindingResolver.resolve(defaults, gesture: g, modifiers: [], app: app, places: places)?.action
    }

    @Test func fiveFingerSwipesSwitchDesktopsOnlyInFullScreen() {
        let left = Gesture.swipe(fingers: 5, direction: .left)
        #expect(action(left) == .windowLayout(.leftHalf))
        #expect(action(left, places: [.fullScreen]) == .systemKey(.desktopRight))
        #expect(action(.swipe(fingers: 5, direction: .right), places: [.fullScreen]) == .systemKey(.desktopLeft))
    }

    @Test func pinchInLeavesFullScreenAndDoesNothingElsewhere() {
        let pinch = Gesture.pinch(fingers: 2, direction: .pinchIn)
        #expect(action(pinch, places: [.fullScreen]) == .window(.exitFullScreen))
        #expect(action(pinch) == nil)
    }

    @Test func tipTapSwitchesTabsInBrowsersAndTracksElsewhere() {
        let right = Gesture.tipTap(side: .right)
        #expect(action(right, app: "com.apple.Safari") == .keyboardShortcut(KeyCombo(key: "tab", modifiers: .control)))
        #expect(action(right, app: "com.google.Chrome") == .keyboardShortcut(KeyCombo(key: "tab", modifiers: .control)))
        // One resting finger is only for tabs; music has the two-finger TipTap, everywhere.
        #expect(action(right, app: "com.apple.finder") == nil)
        #expect(action(.tipTap(side: .right, resting: 2), app: "com.apple.Safari") == .playback(.nextTrack, app: "com.apple.Music"))
        #expect(action(.tipTap(side: .left, resting: 2)) == .playback(.previousTrack, app: "com.apple.Music"))
        #expect(action(.tipTap(side: .middle, resting: 2)) == .playback(.playPause, app: "com.apple.Music"))
    }

    @Test func aTapOnTheMenuBarPlaysOrPausesMusic() {
        #expect(action(.tap(fingers: 1), places: [.menuBar]) == .playback(.playPause, app: "com.apple.Music"))
        #expect(action(.tap(fingers: 1)) == nil)
    }

    @Test func fourFingersRightGoBackLikePaging() {
        #expect(action(.swipe(fingers: 4, direction: .right)) == .previousWindow)
        #expect(action(.swipe(fingers: 4, direction: .left)) == .nextWindow)
    }

    @Test func theDefaultsRaiseNoWarnings() {
        #expect(Validator.warnings(for: defaults.filter(\.enabled)).isEmpty)
    }

    @Test func yourGesturesJoinTheGroupTheyFit() {
        func group(_ g: Gesture, _ a: Action, place: Place = .anywhere) -> Preset.Group? {
            Preset.group(of: Binding(gesture: g, place: place, action: a))
        }
        let swipe = Gesture.swipe(fingers: 3, direction: .up)
        #expect(group(swipe, .windowLayout(.maximize)) == .layout)
        #expect(group(swipe, .nextWindow) == .switching)
        #expect(group(swipe, .systemKey(.nextTrack)) == .music)
        #expect(group(swipe, .playback(.nextTrack, app: "com.apple.Music")) == .music)
        #expect(group(swipe, .adjust(.volume)) == .levels)
        #expect(group(swipe, .window(.exitFullScreen)) == .fullScreen)
        #expect(group(swipe, .windowLayout(.leftHalf), place: .titleBar) == .titleBar)
        #expect(group(swipe, .keyboardShortcut(KeyCombo(key: "t", modifiers: .command))) == nil)
    }
}
