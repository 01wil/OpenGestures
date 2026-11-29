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
}
