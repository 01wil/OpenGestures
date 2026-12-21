// SPDX-License-Identifier: GPL-3.0-or-later

import AppCore
import CoreGraphics
import Foundation

/// Keeps apps from also scrolling, zooming or swiping between pages while a gesture OpenGestures claimed is on
/// the trackpad. One active tap at the HID level, on its own thread, switched on only while armed: the rest of
/// the time it is out of the event path, so pointing and scrolling never wait on OpenGestures.
final class Suppression: @unchecked Sendable {
    private var tap: CFMachPort?
    private var filter = ScrollFilter()
    private var armed = false
    private var disarmTimer: CFRunLoopTimer?
    private var runLoop: CFRunLoop?
    /// Read on the multitouch thread to avoid hopping threads on every frame.
    private let lock = NSLock()
    private var wantedArmed = false
    /// macOS's three-finger drag presses the left button when three fingers touch. With a three-finger tap bound,
    /// that press is held back briefly: dropped if the touch turns out to be a tap, replayed if it becomes a drag.
    private var holdDragPress = false
    private var heldPress: CGEvent?
    /// Claimed fingers are on the trackpad (armed and not yet lifted). Presses are only held back then.
    private var claimedDown = false
    private var replayTimer: CFRunLoopTimer?
    static let dragPressHold = 0.25

    /// Tags events OpenGestures posts itself, so they always pass.
    static let ownEventTag: Int64 = 0x4F47

    init() {
        let ready = DispatchSemaphore(value: 0)
        let thread = Thread { [weak self] in
            self?.runLoop = CFRunLoopGetCurrent()
            ready.signal()
            // A run loop with no sources returns at once; a timer far in the future keeps it alive.
            let keepAlive = CFRunLoopTimerCreateWithHandler(nil, .greatestFiniteMagnitude, 0, 0, 0) { _ in }
            CFRunLoopAddTimer(CFRunLoopGetCurrent(), keepAlive, .commonModes)
            CFRunLoopRun()
        }
        thread.qualityOfService = .userInteractive
        thread.name = "OpenGestures.suppression"
        thread.start()
        ready.wait()
    }

    /// From the multitouch thread on every frame; acts only when the state changes. Lifting keeps the tap on a
    /// little longer to swallow the momentum scroll that follows a claimed gesture.
    func update(claimed: Bool, fingersDown: Bool) {
        let change: Bool? = lock.withLock {
            if claimed, !wantedArmed { wantedArmed = true; return true }
            if wantedArmed, !fingersDown { wantedArmed = false; return false }
            return nil
        }
        guard let change else { return }
        perform { [self] in change ? arm() : lifted() }
    }

    /// Accessibility arrived or went: a tap created without it gets no events.
    func reset() {
        perform { [self] in
            disarm()
            if let tap { CFMachPortInvalidate(tap) }
            tap = nil
        }
    }

    private func perform(_ body: @escaping () -> Void) {
        guard let runLoop else { return }
        CFRunLoopPerformBlock(runLoop, CFRunLoopMode.commonModes.rawValue, body)
        CFRunLoopWakeUp(runLoop)
    }

    func setHoldDragPress(_ on: Bool) {
        perform { [self] in
            guard on != holdDragPress else { return }
            holdDragPress = on
            // The mouse events are part of the mask only when needed.
            if let tap { CFMachPortInvalidate(tap) }
            tap = nil
            armed = false
        }
    }

    /// Off now, whatever the fingers do: the engine stopped, a device went away or the Mac goes to sleep, so no
    /// lift frame may ever come.
    func forceDisarm() {
        lock.withLock { wantedArmed = false }
        perform { [self] in disarm() }
    }

    private func arm() {
        cancelDisarm()
        claimedDown = true
        if armed {
            filter.fingersDown()
            return
        }
        if tap == nil { install() }
        guard let tap else { return }
        armed = true
        filter = ScrollFilter()
        CGEvent.tapEnable(tap: tap, enable: true)
    }

    private func lifted() {
        claimedDown = false
        guard armed else { return }
        filter.fingersLifted()
        cancelDisarm()
        let timer = CFRunLoopTimerCreateWithHandler(nil, CFAbsoluteTimeGetCurrent() + 1.5, 0, 0, 0) { [weak self] _ in self?.disarm() }
        disarmTimer = timer
        CFRunLoopAddTimer(runLoop, timer, .commonModes)
    }

    private func disarm() {
        cancelDisarm()
        claimedDown = false
        replayHeldPress()
        guard armed else { return }
        armed = false
        tap.map { CGEvent.tapEnable(tap: $0, enable: false) }
    }

    /// The held press was the start of a drag after all: send it on, ahead of the movement.
    private func replayHeldPress() {
        guard let press = heldPress else { return }
        dropHeldPress()
        press.setIntegerValueField(.eventSourceUserData, value: Self.ownEventTag)
        press.post(tap: .cghidEventTap)
    }

    private func dropHeldPress() {
        heldPress = nil
        if let replayTimer { CFRunLoopTimerInvalidate(replayTimer) }
        replayTimer = nil
    }

    private func cancelDisarm() {
        if let disarmTimer { CFRunLoopTimerInvalidate(disarmTimer) }
        disarmTimer = nil
    }

    private func install() {
        // rotate, scrollWheel, gesture, magnify, swipe, smartMagnify; with held drag presses also left down, up, dragged
        let types: [UInt64] = [18, 22, 29, 30, 31, 32] + (holdDragPress ? [1, 2, 6] : [])
        let mask = types.reduce(CGEventMask(0)) { $0 | (CGEventMask(1) << $1) }
        let callback: CGEventTapCallBack = { _, type, event, info in
            guard let info else { return Unmanaged.passUnretained(event) }
            return Unmanaged<Suppression>.fromOpaque(info).takeUnretainedValue().handle(type, event)
        }
        guard let port = CGEvent.tapCreate(tap: .cghidEventTap, place: .headInsertEventTap, options: .defaultTap,
                                           eventsOfInterest: mask, callback: callback,
                                           userInfo: Unmanaged.passUnretained(self).toOpaque()) else {
            log.info("app response blocking unavailable until Accessibility is granted")
            return
        }
        CGEvent.tapEnable(tap: port, enable: false)
        CFRunLoopAddSource(runLoop, CFMachPortCreateRunLoopSource(nil, port, 0), .commonModes)
        tap = port
    }

    /// On the tap thread. Reads integer fields only; converting to NSEvent here would be too slow.
    private func handle(_ type: CGEventType, _ event: CGEvent) -> Unmanaged<CGEvent>? {
        let pass = Unmanaged.passUnretained(event)
        // Disabling the tap ourselves also arrives here, as "by user input"; only a timeout is news.
        if type == .tapDisabledByTimeout {
            log.info("macOS switched app response blocking off (timeout); this gesture may also reach the app")
            disarm()
            return pass
        }
        if type == .tapDisabledByUserInput { return pass }
        guard armed, event.getIntegerValueField(.eventSourceUserData) != Self.ownEventTag else { return pass }
        switch type {
        case .leftMouseDown:
            guard holdDragPress, claimedDown, heldPress == nil, let copy = event.copy() else { return pass }
            heldPress = copy
            let timer = CFRunLoopTimerCreateWithHandler(nil, CFAbsoluteTimeGetCurrent() + Self.dragPressHold, 0, 0, 0) { [weak self] _ in
                self?.replayHeldPress()
            }
            replayTimer = timer
            CFRunLoopAddTimer(runLoop, timer, .commonModes)
            return nil
        case .leftMouseDragged:
            guard heldPress != nil, let drag = event.copy() else { return pass }
            // Press first, then this movement, in that order.
            replayHeldPress()
            drag.setIntegerValueField(.eventSourceUserData, value: Self.ownEventTag)
            drag.post(tap: .cghidEventTap)
            return nil
        case .leftMouseUp:
            guard heldPress != nil else { return pass }
            // A tap: the press and its release never reach the app; the tap's own action runs instead.
            dropHeldPress()
            return nil
        default:
            break
        }
        let verdict: ScrollFilter.Verdict = if type.rawValue == 22 {
            filter.scroll(phase: event.getIntegerValueField(.scrollWheelEventScrollPhase),
                          momentum: event.getIntegerValueField(.scrollWheelEventMomentumPhase),
                          continuous: event.getIntegerValueField(.scrollWheelEventIsContinuous) != 0)
        } else {
            // Field 110 is the gesture subtype (undocumented). The Dock's dock-swipe is subtype 23: it must
            // pass, or Mission Control freezes mid-swipe.
            filter.gesture(type: Int64(type.rawValue),
                           subtype: event.getIntegerValueField(CGEventField(rawValue: 110)!))
        }
        switch verdict {
        case .pass: return pass
        case .drop: return nil
        case .passAndDisarm:
            disarm()
            return pass
        case .passZeroed:
            for f: CGEventField in [.scrollWheelEventDeltaAxis1, .scrollWheelEventDeltaAxis2,
                                    .scrollWheelEventFixedPtDeltaAxis1, .scrollWheelEventFixedPtDeltaAxis2,
                                    .scrollWheelEventPointDeltaAxis1, .scrollWheelEventPointDeltaAxis2] {
                event.setIntegerValueField(f, value: 0)
            }
            return pass
        }
    }
}

/// Holds the pointer still for the length of an edge slide. Every way out releases it, and launch releases it
/// unconditionally in case the app died mid-slide.
@MainActor
final class PointerFreeze {
    private(set) var isFrozen = false

    static func releaseAtLaunch() { CGAssociateMouseAndMouseCursorPosition(1) }

    func freeze() {
        guard !isFrozen else { return }
        isFrozen = true
        CGAssociateMouseAndMouseCursorPosition(0)
    }

    func release() {
        guard isFrozen else { return }
        isFrozen = false
        CGAssociateMouseAndMouseCursorPosition(1)
    }
}
