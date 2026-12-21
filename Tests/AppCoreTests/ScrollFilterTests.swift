// SPDX-License-Identifier: GPL-3.0-or-later

import Testing
@testable import AppCore

@Suite struct ScrollFilterTests {
    @Test func dropsMovementButKeepsBeginAndEnd() {
        var f = ScrollFilter()
        #expect(f.scroll(phase: ScrollFilter.began, momentum: 0, continuous: true) == .passZeroed)
        #expect(f.scroll(phase: ScrollFilter.changed, momentum: 0, continuous: true) == .drop)
        #expect(f.scroll(phase: ScrollFilter.ended, momentum: 0, continuous: true) == .passZeroed)
    }

    @Test func swallowsTheMomentumThatFollows() {
        var f = ScrollFilter()
        _ = f.scroll(phase: ScrollFilter.ended, momentum: 0, continuous: true)
        #expect(f.scroll(phase: 0, momentum: 1, continuous: true) == .drop)
        #expect(f.scroll(phase: 0, momentum: 2, continuous: true) == .drop)
        #expect(f.scroll(phase: 0, momentum: ScrollFilter.momentumEnd, continuous: true) == .drop)
        #expect(f.scroll(phase: 0, momentum: 1, continuous: true) == .pass)
    }

    @Test func cancelledScrollHasNoMomentum() {
        var f = ScrollFilter()
        _ = f.scroll(phase: ScrollFilter.cancelled, momentum: 0, continuous: true)
        #expect(f.scroll(phase: 0, momentum: 1, continuous: true) == .pass)
    }

    @Test func mouseWheelAlwaysPasses() {
        var f = ScrollFilter()
        #expect(f.scroll(phase: 0, momentum: 0, continuous: false) == .pass)
    }

    @Test func newScrollAfterLiftEndsFiltering() {
        var f = ScrollFilter()
        f.fingersLifted()
        #expect(f.scroll(phase: ScrollFilter.began, momentum: 0, continuous: true) == .passAndDisarm)
    }

    @Test func aNewTouchBeforeTheTimerIsClaimedAgain() {
        var f = ScrollFilter()
        f.fingersLifted()
        f.fingersDown()
        #expect(f.scroll(phase: ScrollFilter.began, momentum: 0, continuous: true) == .passZeroed)
        #expect(f.scroll(phase: ScrollFilter.changed, momentum: 0, continuous: true) == .drop)
    }

    @Test func aPinchAfterTheLiftIsTheUsers() {
        var f = ScrollFilter()
        f.fingersLifted()
        #expect(f.gesture(subtype: 8) == .passAndDisarm)
        #expect(f.otherGesture() == .passAndDisarm)
    }

    @Test func dropsPinchRotateSwipeAndSmartZoomOnly() {
        let f = ScrollFilter()
        for s: Int64 in [5, 8, 16, 22] { #expect(f.gesture(subtype: s) == .drop) }
        for s: Int64 in [0, 11, 23] { #expect(f.gesture(subtype: s) == .pass) }
    }

    @Test func theDocksOwnSwipeAlwaysPasses() {
        let f = ScrollFilter()
        #expect(ScrollFilter.dockSwipeSubtype == 23)
        // Mission Control, App Exposé, Spaces: a type 30 event with subtype 23 (kIOHIDEventTypeDockSwipe).
        // It is the system's gesture, not an app reacting to ours: dropping it freezes Mission Control.
        #expect(f.gesture(type: 30, subtype: 23) == .pass)
        // Its companion type 29 marker (subtype 0) passes as it always did.
        #expect(f.gesture(type: 29, subtype: 0) == .pass)
        // The other old-style gesture events are still dropped while a claimed touch is on.
        #expect(f.gesture(type: 30, subtype: 8) == .drop)
        #expect(f.gesture(type: 31, subtype: 0) == .drop)
        #expect(f.gesture(type: 18, subtype: 0) == .drop)
        #expect(f.gesture(type: 32, subtype: 0) == .drop)
    }

    @Test func aDockSwipeAfterTheLiftDoesNotDisarm() {
        var f = ScrollFilter()
        f.fingersLifted()
        #expect(f.gesture(type: 30, subtype: 23) == .pass)
        #expect(f.gesture(type: 29, subtype: 8) == .passAndDisarm)
    }
}
