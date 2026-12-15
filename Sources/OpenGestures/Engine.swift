// SPDX-License-Identifier: GPL-3.0-or-later

import Actions
import AppCore
import AppKit
import Config
import IOKit
import Model
import MultitouchBridge
import Windows

/// Trackpad frames → per-device recognisers → binding → action. Frames are processed on the
/// MultitouchSupport thread; only recognised gestures (rare) hop to the main actor.
@MainActor
final class Engine {
    private let pipeline = GesturePipeline()
    private let windows = WindowController()
    private let report: @MainActor (_ message: String, _ kind: String) -> Void
    private lazy var runner = ActionRunner(windows: WindowCommandsAdapter(controller: windows), onError: { [weak self] error in
        Task { @MainActor in self?.report(error.message, error.kind) }
    })
    private var bindings: [Binding] = []
    private let suppression = Suppression()
    private let freeze = PointerFreeze()
    private let feedback = Feedback()
    private var settings = Settings()
    private var lastKeyDown = 0.0
    private var lastSlideHaptic: (gesture: Gesture, at: Double)?
    private var keyMonitor: Any?
    /// Shared with the multitouch thread.
    private let touchState = TouchState()
    private var taps = TapArbiter<Modifiers>()
    /// What was under the pointer when the first step of the current touch fired; later chained steps act on the
    /// same window or app even after the first step moved it.
    private var touchPlace: PlaceHit?
    private var tapTimer: DispatchWorkItem?
    private var enabled = false
    private var running = false
    /// Recording: what the user performs goes to the editor instead of running.
    private var recorder: ((Recording) -> Void)?
    private var recorded: [(GestureEvent, Modifiers)] = []
    private var recordFinish: DispatchWorkItem?
    private var touchObserver: (@MainActor ([Touch]) -> Void)?
    private var notificationPort: IONotificationPortRef?
    private var pressureTap: CFMachPort?
    private var pressureStage = 0
    private lazy var rescans = RescanSchedule(
        after: { delay, body in DispatchQueue.main.asyncAfter(deadline: .now() + delay) { MainActor.assumeIsolated { body() } } },
        rescan: { [unowned self] in restart() })

    init(report: @escaping @MainActor (_ message: String, _ kind: String) -> Void) {
        self.report = report
    }

    func start() {
        PointerFreeze.releaseAtLaunch()
        windows.start()
        NSWorkspace.shared.notificationCenter.addObserver(forName: NSWorkspace.willSleepNotification, object: nil, queue: .main) { _ in
            MainActor.assumeIsolated { self.touchesGone() }
        }
        NSWorkspace.shared.notificationCenter.addObserver(forName: NSWorkspace.didWakeNotification, object: nil, queue: .main) { _ in
            MainActor.assumeIsolated { self.restartSoon() }
        }
        watchDevices()
        updateRunning()
    }

    /// Accessibility was just granted: the window tracker needs AX to follow focus.
    func accessibilityGranted() {
        windows.restart()
        suppression.reset()
        // A tap created before access was granted gets no events, so make a new one.
        if running {
            stopPressureTap()
            startPressureTap()
        }
    }

    func configure(bindings: [Binding], settings: Settings) {
        self.bindings = bindings
        self.settings = settings
        watchTyping(settings.ignoreTapsWhileTyping)
        self.enabled = settings.enabled
        pipeline.setSensitivity(settings.sensitivity, cornerSize: settings.cornerSize)
        updateWants()
        // Finger counts that claim the touch from apps: three or more, used by an enabled binding.
        touchState.setClaimedCounts(settings.blockAppResponses
            ? Set(bindings.filter(\.enabled).map(\.gesture.fingers).filter { $0 >= 3 }) : [])
        // Three fingers that only tap (a three-finger tap, or a tap beside two resting fingers): with three-finger drag
        // on, macOS presses the button when the third lands, so the press is held back until it's clear it's a drag.
        let threeFingerTap = bindings.contains { b in
            guard b.enabled else { return false }
            if case .tipTap(_, 2) = b.gesture { return true }
            return [.tap(fingers: 3), .doubleTap(fingers: 3)].contains(b.gesture)
        }
        suppression.setHoldDragPress(settings.blockAppResponses && threeFingerTap && SystemGestureConflicts.threeFingerDragOnThisMac)
        updateRunning()
    }

    struct Recording {
        var gesture: Gesture
        /// The first step, when the user did a chain without lifting.
        var after: Gesture?
        var modifiers: Modifiers
    }

    /// The next whole touch goes to `completion` instead of running a binding, chains included: it finishes once
    /// the fingers have lifted and no second tap followed. Works while paused.
    func record(_ completion: @escaping (Recording) -> Void) {
        recorder = completion
        recorded = []
        recordFinish?.cancel()
        updateWants()
        updateRunning()
    }

    private func finishRecording() {
        guard let recorder, let (first, held) = recorded.first else { return }
        let second = recorded.first { $0.0.after == first.gesture }?.0.gesture
        self.recorder = nil
        recorded = []
        updateWants()
        updateRunning()
        recorder(Recording(gesture: second ?? first.gesture, after: second == nil ? nil : first.gesture, modifiers: held))
    }

    /// Live touches for the editor's drawing, on the main actor, about 30 times a second; nil stops it.
    /// Keeps the trackpad read while paused, like recording.
    func observeTouches(_ observer: (@MainActor ([Touch]) -> Void)?) {
        touchObserver = observer
        touchState.setObserving(observer != nil) { touches in
            DispatchQueue.main.async { MainActor.assumeIsolated { self.touchObserver?(touches) } }
        }
        updateRunning()
    }

    func cancelRecording() {
        recorder = nil
        recorded = []
        recordFinish?.cancel()
        updateWants()
        updateRunning()
    }

    /// While recording every gesture can be performed; otherwise only bound ones may hold others back.
    private func updateWants() {
        let enabled = bindings.filter(\.enabled)
        let bound = Set(enabled.map(\.gesture)), chained = Set(enabled.compactMap(\.after))
        let all = recorder != nil
        pipeline.setWants({ all || bound.contains($0) }, continues: { all ? $0.canContinue : chained.contains($0) })
    }

    private var now: Double { ProcessInfo.processInfo.systemUptime }

    /// Taps wait for a possible double tap only when one with the same fingers is bound.
    private func arbitrate(_ events: [GestureEvent], modifiers: Modifiers) {
        // Judged when the tap happens, not after it waited for a possible double tap.
        let typing = recorder == nil && settings.ignoreTapsWhileTyping && now - lastKeyDown < Self.typingPause
        let events = events.filter { event in
            guard typing, Self.isTap(event.gesture) else { return true }
            log.info("gesture \(event.gesture.id, privacy: .public) ignored while typing")
            return false
        }
        guard !events.isEmpty else { return }
        let bound = recorder != nil ? Set(Gesture.doubleTapFingers) : Set(bindings.filter(\.enabled).compactMap { b -> Int? in
            if case let .doubleTap(n) = b.gesture { return n }
            return nil
        })
        let ready = taps.feed(events, context: modifiers, at: now, wantsDoubleTap: bound.contains)
        for (event, held) in ready { handle([event], modifiers: held) }
        scheduleTapFlush()
    }

    private func scheduleTapFlush() {
        tapTimer?.cancel()
        guard let deadline = taps.deadline else { return }
        let work = DispatchWorkItem { [weak self] in
            MainActor.assumeIsolated {
                guard let self else { return }
                for (event, held) in self.taps.flush(at: self.now) { self.handle([event], modifiers: held) }
                self.scheduleTapFlush()
            }
        }
        tapTimer = work
        DispatchQueue.main.asyncAfter(deadline: .now() + max(deadline - now, 0), execute: work)
    }

    private func updateRunning() {
        let wanted = enabled || recorder != nil || touchObserver != nil
        guard wanted != running else { return }
        running = wanted
        if wanted {
            let pipeline = pipeline, suppression = suppression, touchState = touchState
            MultitouchBridge.shared.start(perDevice: { device, frame in
                let events = pipeline.process(device: device, frame: frame)
                let n = pipeline.fingersDown
                // Fingers show up hovering a few frames before they touch, and a fast swipe's first two fingers
                // start a scroll before the rest land; counting hovering contacts arms the filter that much earlier.
                let near = frame.touches.filter { (2...4).contains($0.state) && $0.size < 2 }.count
                suppression.update(claimed: touchState.claims(max(n, near)), fingersDown: n > 0 || near > 0)
                touchState.observe(frame)
                if touchState.fingersChanged(to: n) {
                    DispatchQueue.main.async { MainActor.assumeIsolated { self.fingersChanged(n) } }
                }
                guard !events.isEmpty else { return }
                let modifiers = Modifiers(CGEventSource.flagsState(.combinedSessionState))
                DispatchQueue.main.async {
                    MainActor.assumeIsolated { self.arbitrate(events, modifiers: modifiers) }
                }
            })
            log.info("engine started, \(MultitouchBridge.shared.deviceCount) trackpad(s)")
            startPressureTap()
        } else {
            stopPressureTap()
            touchesGone()
            rescans.cancel()
            MultitouchBridge.shared.stop()
            pipeline.reset()
            taps.reset()
            tapTimer?.cancel()
            log.info("engine stopped")
        }
    }

    private func handle(_ events: [GestureEvent], modifiers: Modifiers) {
        for event in events {
            if recorder != nil {
                // A slide reports many deltas; one is enough to know it.
                if !recorded.contains(where: { $0.0.gesture == event.gesture && $0.0.after == event.after }) {
                    recorded.append((event, modifiers))
                }
                continue
            }
            guard enabled else { return }
            let (app, pointerWindow) = app(for: event)
            let hit = place(for: event)
            let dispatch = Dispatcher.dispatch(event, bindings: bindings, modifiers: modifiers, app: app, places: hit.places)
            let binding = BindingResolver.resolve(bindings, gesture: event.gesture, after: event.after, modifiers: modifiers,
                                                  app: app, places: hit.places)
            // Sliding gestures send a stream of deltas; log only the discrete ones.
            if event.delta == nil {
                // Never the action itself: scripts, URLs and paths stay out of the log.
                let what: String = switch dispatch {
                case let .run(action)?: action.kind.rawValue
                case .adjust?: "adjust"
                case nil: "no binding"
                }
                let step = event.after.map { " after \($0.id)" } ?? ""
                let place = binding.map { $0.place == .anywhere ? "" : " on \($0.place.rawValue)" } ?? ""
                log.info("gesture \(event.gesture.id, privacy: .public)\(step, privacy: .public)\(place, privacy: .public) → \(what, privacy: .public)")
            }
            if dispatch != nil, let strength = binding?.haptic ?? (event.after != nil ? .light : nil) {
                // A slide reports a delta per frame; tick it once when it starts, not on every delta.
                if event.delta == nil || slideHapticIsDue(event.gesture) { playHaptic(strength) }
            }
            switch dispatch {
            case let .run(action)?:
                let windowTarget = binding.flatMap { self.target($0.place, hit) }
                let run = { [self] in
                    windows.target = windowTarget
                    runner.run(action)
                    windows.target = nil
                }
                // A gesture limited to an app, over a window of it in the background: that window comes forward
                // first, so a shortcut reaches it and not the front app.
                if let binding, !binding.isGlobal, let w = pointerWindow,
                   w.pid != NSWorkspace.shared.frontmostApplication?.processIdentifier {
                    windows.focus(window: w.id, pid: w.pid)
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.2) { MainActor.assumeIsolated { run() } }
                } else {
                    run()
                }
                if settings.showFeedback, let binding { feedback.show(binding.title, symbol: event.gesture.symbolName) }
            case let .adjust(target, delta)?:
                if keepsPointerStill(event.gesture, modifiers: modifiers, app: app) { holdPointer() }
                runner.adjust(target, delta: delta)
            case nil: break
            }
        }
    }

    /// Haptic feedback for a binding's chosen preset. The trackpad actuator is the one that works for a
    /// menu-bar accessory app; NSHapticFeedbackManager is kept as a fallback when no actuator opens.
    private func playHaptic(_ feedback: HapticFeedback) {
        if HapticActuator.shared.play(feedback) { return }
        let pattern: NSHapticFeedbackManager.FeedbackPattern = switch feedback {
        case .veryLight, .light, .lightThenStrong, .doubleLight, .springLight, .tripleLight, .light2:
            .alignment
        case .strong, .doubleStrong, .springStrong, .tripleStrong, .forceClick, .silentForceClick:
            .levelChange
        default:
            .generic
        }
        NSHapticFeedbackManager.defaultPerformer.perform(pattern, performanceTime: .now)
    }

    /// True when a sliding gesture has not ticked for its haptic recently.
    private func slideHapticIsDue(_ gesture: Gesture) -> Bool {
        let now = ProcessInfo.processInfo.systemUptime
        if let last = lastSlideHaptic, last.gesture == gesture, now - last.at < 0.5 { return false }
        lastSlideHaptic = (gesture, now)
        return true
    }

    // MARK: Typing

    /// A hand resting on the trackpad while typing can register taps; skip them this soon after a key press.
    private static let typingPause = 0.5

    private static func isTap(_ g: Gesture) -> Bool {
        switch g {
        case .tap, .doubleTap, .tipTap, .cornerTap: true
        default: false
        }
    }

    private func watchTyping(_ on: Bool) {
        if on, keyMonitor == nil {
            // Only the time of the press is kept, never the key.
            keyMonitor = NSEvent.addGlobalMonitorForEvents(matching: .keyDown) { [weak self] _ in
                MainActor.assumeIsolated { self?.lastKeyDown = ProcessInfo.processInfo.systemUptime }
            }
        } else if !on, let monitor = keyMonitor {
            NSEvent.removeMonitor(monitor)
            keyMonitor = nil
        }
    }

    // MARK: Pointer

    private func keepsPointerStill(_ gesture: Gesture, modifiers: Modifiers, app: String?) -> Bool {
        BindingResolver.resolve(bindings, gesture: gesture, modifiers: modifiers, app: app)?.keepPointerStill ?? false
    }

    /// The slide was recognised a little after the finger started moving; put the pointer back where it was.
    private func holdPointer() {
        guard !freeze.isFrozen else { return }
        freeze.freeze()
        if let origin = touchState.pointerAtTouch { CGWarpMouseCursorPosition(origin) }
    }

    /// Frames come continuously while a finger is down. If they stop without a lift (a driver hiccup), whatever
    /// the touch holds (frozen pointer, armed filter) is let go after a moment.
    private var watchdog: Timer?

    private func watchFrames(_ fingersDown: Bool) {
        watchdog?.invalidate()
        watchdog = nil
        guard fingersDown else { return }
        watchdog = Timer.scheduledTimer(withTimeInterval: 0.25, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated {
                guard let self, ProcessInfo.processInfo.systemUptime - self.touchState.lastFrameAt > 0.3 else { return }
                log.info("trackpad frames stopped mid-touch; releasing")
                self.watchdog?.invalidate()
                self.watchdog = nil
                self.touchesGone()
                // The stalled touch must not continue into the next one. A tap waiting for its double-tap window
                // belongs to an earlier, finished touch and still runs.
                self.pipeline.reset()
            }
        }
    }

    private func fingersChanged(_ n: Int) {
        watchFrames(n > 0)
        if recorder != nil {
            recordFinish?.cancel()
            if n == 0 {
                // Long enough for a double tap's second tap, or a click's release, to arrive.
                let work = DispatchWorkItem { [weak self] in MainActor.assumeIsolated { self?.finishRecording() } }
                recordFinish = work
                DispatchQueue.main.asyncAfter(deadline: .now() + TapArbiter<Modifiers>.window + 0.1, execute: work)
            }
        }
        if n == 0 {
            freeze.release()
            touchPlace = nil
        }
    }

    // MARK: Places

    /// The app a gesture limited to apps is checked against: the one whose window is under the pointer, else the
    /// front app. The window is looked up only when some binding of this gesture is limited to apps.
    private func app(for event: GestureEvent) -> (String?, (id: CGWindowID, pid: pid_t)?) {
        let front = NSWorkspace.shared.frontmostApplication?.bundleIdentifier
        guard bindings.contains(where: { $0.enabled && !$0.isGlobal && $0.gesture == event.gesture && $0.after == event.after }),
              let point = CGEvent(source: nil)?.location, let w = PlaceProbe.window(at: point),
              let owner = NSRunningApplication(processIdentifier: w.pid)?.bundleIdentifier else { return (front, nil) }
        return (owner, w)
    }

    /// Checked once per touch, for the places some binding of this gesture is limited to.
    private func place(for event: GestureEvent) -> PlaceHit {
        if event.after != nil || event.delta != nil, let touchPlace { return touchPlace }
        let wanted = BindingResolver.places(bindings, for: event.gesture)
            .union(bindings.filter { $0.enabled && $0.after == event.gesture && $0.place != .anywhere }.map(\.place))
        guard !wanted.isEmpty, let point = CGEvent(source: nil)?.location else { return PlaceHit() }
        let hit = PlaceProbe.probe(wanted, at: point)
        touchPlace = hit
        return hit
    }

    private func target(_ place: Place, _ hit: PlaceHit) -> WindowController.Target? {
        switch place {
        case .titleBar: hit.window.map { .window($0.element, pid: $0.pid) }
        case .dock: hit.dockApp.flatMap { pid in hit.dockItem.map { .dockApp(pid: pid, item: $0) } }
        case .anywhere, .menuBar, .fullScreen: nil
        }
    }

    // MARK: Force click

    /// macOS turns trackpad pressure into pressure events: stage 1 is a click, stage 2 a force click. It
    /// applies the user's click pressure setting, so OpenGestures uses its stages and adds the finger count.
    /// Listening needs Accessibility; without it creating the tap fails and is retried once access arrives.
    private func startPressureTap() {
        guard pressureTap == nil else { return }
        // Pressure arrives in the event stream as gesture events (type 29, no CGEventType case); NSEvent tells
        // them apart. Type 34, NSEvent's own pressure type, was never seen on macOS 27 but costs nothing.
        let mask = CGEventMask(1) << CGEventMask(NSEvent.EventType.gesture.rawValue)
            | CGEventMask(1) << CGEventMask(NSEvent.EventType.pressure.rawValue)
        let callback: CGEventTapCallBack = { _, type, event, context in
            if let context {
                let engine = Unmanaged<Engine>.fromOpaque(context).takeUnretainedValue()
                // The tap runs on the main run loop.
                MainActor.assumeIsolated {
                    if type == .tapDisabledByTimeout || type == .tapDisabledByUserInput {
                        engine.pressureTap.map { CGEvent.tapEnable(tap: $0, enable: true) }
                    } else if let ns = NSEvent(cgEvent: event), ns.type == .pressure {
                        engine.pressure(stage: ns.stage, flags: event.flags)
                    }
                }
            }
            return Unmanaged.passUnretained(event)
        }
        guard let tap = CGEvent.tapCreate(tap: .cgSessionEventTap, place: .tailAppendEventTap, options: .listenOnly,
                                          eventsOfInterest: mask, callback: callback,
                                          userInfo: Unmanaged.passUnretained(self).toOpaque()) else {
            log.info("force click unavailable until Accessibility is granted")
            return
        }
        pressureTap = tap
        log.info("listening for force clicks")
        CFRunLoopAddSource(CFRunLoopGetMain(), CFMachPortCreateRunLoopSource(nil, tap, 0), .commonModes)
    }

    private func stopPressureTap() {
        guard let tap = pressureTap else { return }
        CGEvent.tapEnable(tap: tap, enable: false)
        CFMachPortInvalidate(tap)
        pressureTap = nil
        pressureStage = 0
    }

    private func pressure(stage: Int, flags: CGEventFlags) {
        guard stage != pressureStage else { return }
        pressureStage = stage
        let events = pipeline.pressure(stage)
        if !events.isEmpty { arbitrate(events, modifiers: Modifiers(flags)) }
    }

    // MARK: Device changes

    /// Debounced: a device that just appeared may not deliver frames yet, and wake sends several events.
    /// Retried with backoff while no device shows up (after wake the list can come back empty).
    private func restartSoon() {
        touchesGone()
        rescans.begin()
    }

    /// No lift frame will come for the touch in progress (sleep, device change, stop): undo everything a touch holds.
    private func touchesGone() {
        freeze.release()
        suppression.forceDisarm()
        touchState.reset()
        touchPlace = nil
    }

    /// True when done: a trackpad was found, or the engine is stopped.
    private func restart() -> Bool {
        guard running else { return true }
        HapticActuator.shared.reset()
        MultitouchBridge.shared.restart(between: pipeline.reset)
        let count = MultitouchBridge.shared.deviceCount
        log.info("engine restarted, \(count) trackpad(s)")
        return count > 0
    }

    /// IOKit tells us when a multitouch device (e.g. a Magic Trackpad) appears or disappears.
    private func watchDevices() {
        guard let port = IONotificationPortCreate(kIOMainPortDefault) else { return }
        notificationPort = port
        CFRunLoopAddSource(CFRunLoopGetMain(), IONotificationPortGetRunLoopSource(port).takeUnretainedValue(), .defaultMode)
        let context = Unmanaged.passUnretained(self).toOpaque()
        let callback: IOServiceMatchingCallback = { context, iterator in
            Engine.drain(iterator)
            guard let context else { return }
            MainActor.assumeIsolated { Unmanaged<Engine>.fromOpaque(context).takeUnretainedValue().restartSoon() }
        }
        for type in [kIOFirstMatchNotification, kIOTerminatedNotification] {
            var iterator: io_iterator_t = 0
            IOServiceAddMatchingNotification(port, type, IOServiceMatching("AppleMultitouchDevice"), callback, context, &iterator)
            // Draining arms the notification; the devices already present need no restart.
            Engine.drain(iterator)
        }
    }

    private nonisolated static func drain(_ iterator: io_iterator_t) {
        while case let service = IOIteratorNext(iterator), service != 0 { IOObjectRelease(service) }
    }
}

/// Windows.WindowController reports failure with false; the action runner expects a throw.
struct WindowCommandsAdapter: WindowCommands {
    let controller: WindowController

    private func perform(_ failure: String, _ body: @escaping @MainActor @Sendable (WindowController) -> Bool) throws {
        let controller = controller
        let ok = Thread.isMainThread
            ? MainActor.assumeIsolated { body(controller) }
            : DispatchQueue.main.sync { MainActor.assumeIsolated { body(controller) } }
        guard ok else {
            let front = NSWorkspace.shared.frontmostApplication?.bundleIdentifier ?? "none"
            log.error("window action failed, frontmost app: \(front, privacy: .public)")
            throw ActionError.failed(AXIsProcessTrusted() ? failure : "OpenGestures needs Accessibility access to control windows (Settings › Permissions).")
        }
    }

    func focusPreviousWindow() throws { try perform("No previous window to switch to.") { $0.focusPreviousWindow() } }
    func focusNextWindow() throws { try perform("No next window to switch to.") { $0.focusNextWindow() } }
    func moveFocusedWindowToPreviousDisplay() throws { try perform("No other display to move the window to.") { $0.moveFocusedWindowToPreviousDisplay() } }
    func moveFocusedWindowToNextDisplay() throws { try perform("No other display to move the window to.") { $0.moveFocusedWindowToNextDisplay() } }
    func apply(layout: WindowLayout) throws { try perform("No window to arrange.") { $0.apply(layout: layout) } }
    func moveCursorToNextDisplay() throws { try perform("No other display to move the pointer to.") { $0.moveCursorToNextDisplay() } }
    func perform(_ command: WindowCommand) throws { try perform("Nothing to \(command.title.lowercased()).") { $0.perform(command) } }
}

/// State the multitouch thread reads on every frame, kept cheap and lock-protected.
final class TouchState: @unchecked Sendable {
    private let lock = NSLock()
    private var claimedCounts: Set<Int> = []
    private var lastCount = 0
    private var pointer: CGPoint?

    func setClaimedCounts(_ counts: Set<Int>) { lock.withLock { claimedCounts = counts } }

    func reset() { lock.withLock { lastCount = 0; pointer = nil } }

    /// Six or more contacts are five fingers plus a thumb or palm edge.
    func claims(_ fingers: Int) -> Bool { lock.withLock { claimedCounts.contains(min(fingers, 5)) } }

    /// True when the count differs from the last frame. The first finger down records where the pointer was.
    func fingersChanged(to n: Int) -> Bool {
        lock.withLock {
            guard n != lastCount else { return false }
            if lastCount == 0, n > 0 { pointer = CGEvent(source: nil)?.location }
            lastCount = n
            return true
        }
    }

    var pointerAtTouch: CGPoint? { lock.withLock { pointer } }

    private var observer: (@Sendable ([Touch]) -> Void)?
    private var lastSent = 0.0

    func setObserving(_ on: Bool, _ deliver: @escaping @Sendable ([Touch]) -> Void) {
        lock.withLock { observer = on ? deliver : nil }
    }

    /// Uptime of the last frame, any device.
    var lastFrameAt: Double { lock.withLock { lastFrame } }
    private var lastFrame = 0.0

    /// Passes frames on at most 30 times a second, and always the one where the fingers lift.
    func observe(_ frame: TouchFrame) {
        lock.withLock { lastFrame = ProcessInfo.processInfo.systemUptime }
        let send: (@Sendable ([Touch]) -> Void)? = lock.withLock {
            guard let observer, frame.touches.isEmpty || frame.timestamp - lastSent >= 1 / 30 else { return nil }
            lastSent = frame.timestamp
            return observer
        }
        send?(frame.touches)
    }
}
