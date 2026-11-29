// SPDX-License-Identifier: GPL-3.0-or-later

import CoreGraphics
import Model
import Testing
@testable import AppCore

/// Four fingers travelling 0.3 to the left over 0.2 s at 90 Hz, then lifting.
func fourFingerSwipeLeft() -> [TouchFrame] {
    var frames: [TouchFrame] = []
    var t = 0.0
    while t <= 0.32 {
        let k = min(max((t - 0.08) / 0.2, 0), 1)
        frames.append(TouchFrame(timestamp: t, touches: (0..<4).map { i in
            Touch(id: i + 1, x: Float(0.38 + Double(i) * 0.08 - 0.3 * k), y: 0.45)
        }))
        t += 1 / 90
    }
    frames.append(TouchFrame(timestamp: t, touches: []))
    return frames
}

@Suite struct PipelineTests {
    let swipeLeft = GestureEvent(.swipe(fingers: 4, direction: .left))

    @Test func recognisesASwipe() {
        let p = GesturePipeline()
        #expect(fourFingerSwipeLeft().flatMap { p.process(device: 1, frame: $0) } == [swipeLeft])
    }

    @Test func devicesDoNotDisturbEachOther() {
        let p = GesturePipeline()
        var events: [GestureEvent] = []
        for frame in fourFingerSwipeLeft() {
            events += p.process(device: 1, frame: frame)
            events += p.process(device: 2, frame: TouchFrame(timestamp: frame.timestamp, touches: []))
        }
        #expect(events == [swipeLeft])
    }

    /// Three fingers resting for 0.2 s, as a press before it gets hard enough for a force click.
    func threeFingersDown(until end: Double = 0.2) -> [TouchFrame] {
        stride(from: 0.0, through: end, by: 1 / 90).map { t in
            TouchFrame(timestamp: t, touches: (0..<3).map { Touch(id: $0 + 1, x: Float(0.4 + Double($0) * 0.08), y: 0.45) })
        }
    }

    /// No force swipe bound, so force clicks fire at the press.
    func pipeline() -> GesturePipeline {
        let p = GesturePipeline()
        p.setWants { if case .forceSwipe = $0 { false } else { true } }
        return p
    }

    @Test func forceClickCountsTheFingersDown() {
        let p = pipeline()
        _ = threeFingersDown().flatMap { p.process(device: 1, frame: $0) }
        _ = p.process(device: 2, frame: TouchFrame(timestamp: 0.2, touches: []))
        #expect(p.pressure(1).isEmpty)
        #expect(p.pressure(2) == [GestureEvent(.forceClick(fingers: 3))])
        #expect(p.pressure(0).isEmpty)
    }

    @Test func pressureWithoutFingersIsNothing() {
        let p = pipeline()
        #expect(p.pressure(2).isEmpty)
        _ = p.process(device: 1, frame: TouchFrame(timestamp: 0, touches: []))
        #expect(p.pressure(1).isEmpty)
        #expect(p.pressure(0).isEmpty)
    }

    @Test func forceClickIsNotAlsoATap() {
        let p = GesturePipeline()
        let press = threeFingersDown(until: 0.12)
        let lift = TouchFrame(timestamp: 0.14, touches: [])
        // Short enough to be a three-finger tap without the press.
        #expect((press + [lift]).flatMap { p.process(device: 1, frame: $0) } == [GestureEvent(.tap(fingers: 3))])
        let q = pipeline()
        _ = press.flatMap { q.process(device: 1, frame: $0) }
        _ = q.pressure(1)
        #expect(q.pressure(2) == [GestureEvent(.forceClick(fingers: 3))])
        #expect(q.process(device: 1, frame: lift).isEmpty)
    }

    @Test func clickFiresOnReleaseAndIsNotAlsoATap() {
        let p = pipeline()
        _ = threeFingersDown(until: 0.12).flatMap { p.process(device: 1, frame: $0) }
        #expect(p.pressure(1).isEmpty)
        #expect(p.pressure(0) == [GestureEvent(.click(fingers: 3))])
        #expect(p.process(device: 1, frame: TouchFrame(timestamp: 0.14, touches: [])).isEmpty)
    }

    /// The lift frame can reach us before macOS reports the release.
    @Test func clickFiresWhenTheReleaseComesAfterTheLift() {
        let p = pipeline()
        _ = threeFingersDown(until: 0.12).flatMap { p.process(device: 1, frame: $0) }
        _ = p.pressure(1)
        #expect(p.process(device: 1, frame: TouchFrame(timestamp: 0.2, touches: [])).isEmpty)
        #expect(p.pressure(0) == [GestureEvent(.click(fingers: 3))])
    }

    @Test func pressBelongsToTheTrackpadWithTheMostFingers() {
        let p = pipeline()
        for f in threeFingersDown() {
            _ = p.process(device: 1, frame: f)
            _ = p.process(device: 2, frame: TouchFrame(timestamp: f.timestamp, touches: [Touch(id: 9, x: 0.5, y: 0.5)]))
        }
        _ = p.pressure(1)
        #expect(p.pressure(2) == [GestureEvent(.forceClick(fingers: 3))])
    }

    @Test func oneFingerInACornerIsACornerForceClick() {
        func pressed(at x: Float, _ y: Float) -> [GestureEvent] {
            let p = pipeline()
            for t in stride(from: 0.0, through: 0.2, by: 1 / 90) {
                _ = p.process(device: 1, frame: TouchFrame(timestamp: t, touches: [Touch(id: 1, x: x, y: y)]))
            }
            return p.pressure(1) + p.pressure(2)
        }
        #expect(pressed(at: 0.97, 0.03) == [GestureEvent(.cornerForceClick(corner: .bottomRight))])
        #expect(pressed(at: 0.03, 0.97) == [GestureEvent(.cornerForceClick(corner: .topLeft))])
        // Where a real top-right press landed, outside the tap corner zone.
        #expect(pressed(at: 0.978, 0.88) == [GestureEvent(.cornerForceClick(corner: .topRight))])
        #expect(pressed(at: 0.2, 0.03) == [GestureEvent(.forceClick(fingers: 1))])
        #expect(pressed(at: 0.5, 0.5) == [GestureEvent(.forceClick(fingers: 1))])
    }

    @Test func lowerSensitivityNeedsMoreMovement() {
        let p = GesturePipeline()
        p.setSensitivity(0)
        let short = fourFingerSwipeLeft().map { f in
            TouchFrame(timestamp: f.timestamp, touches: f.touches.map { var t = $0; t.x = 0.5 + (t.x - 0.5) * 0.5; return t })
        }
        #expect(short.flatMap { p.process(device: 1, frame: $0) }.isEmpty)
    }
}

@Suite struct DispatcherTests {
    let left = Gesture.swipe(fingers: 4, direction: .left)
    let slide = Gesture.edgeSlide(edge: .right)

    @Test func discreteGestureRunsTheResolvedAction() {
        let bindings = [Binding(gesture: left, action: .previousWindow),
                        Binding(gesture: left, modifiers: .command, action: .previousDisplay)]
        #expect(Dispatcher.dispatch(GestureEvent(left), bindings: bindings, modifiers: .command, app: nil) == .run(.previousDisplay))
        #expect(Dispatcher.dispatch(GestureEvent(left), bindings: bindings, modifiers: [], app: nil) == .run(.previousWindow))
    }

    @Test func appBindingWins() {
        let bindings = [Binding(gesture: left, action: .previousWindow),
                        Binding(gesture: left, apps: ["com.apple.Safari"], action: .keyboardShortcut(KeyCombo(key: "[", modifiers: .command)))]
        #expect(Dispatcher.dispatch(GestureEvent(left), bindings: bindings, modifiers: [], app: "com.apple.Safari")
                == .run(.keyboardShortcut(KeyCombo(key: "[", modifiers: .command))))
    }

    @Test func continuousGestureAdjusts() {
        let bindings = [Binding(gesture: slide, action: .adjust(.volume))]
        #expect(Dispatcher.dispatch(GestureEvent(slide, delta: 0.1), bindings: bindings, modifiers: [], app: nil) == .adjust(.volume, 0.1))
    }

    @Test func mismatchedKindsDoNothing() {
        let bindings = [Binding(gesture: slide, action: .nextWindow), Binding(gesture: left, action: .adjust(.volume))]
        #expect(Dispatcher.dispatch(GestureEvent(slide, delta: 0.1), bindings: bindings, modifiers: [], app: nil) == nil)
        #expect(Dispatcher.dispatch(GestureEvent(left), bindings: bindings, modifiers: [], app: nil) == nil)
    }

    @Test func cgFlagsMapToModifiers() {
        #expect(Modifiers(CGEventFlags([.maskCommand, .maskAlternate, .maskAlphaShift])) == [.command, .option])
        #expect(Modifiers(CGEventFlags([.maskShift, .maskControl])) == [.shift, .control])
        #expect(Modifiers(CGEventFlags()) == [])
    }
}
