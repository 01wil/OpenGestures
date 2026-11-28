// SPDX-License-Identifier: GPL-3.0-or-later

import CoreGraphics
import Config
import Foundation
import Model
import Recognizer

/// One recogniser per trackpad, so two devices' frames never mix into one gesture.
/// Called from MultitouchSupport threads; the lock serialises access.
public final class GesturePipeline: @unchecked Sendable {
    private let lock = NSLock()
    private var tuning: Tuning
    private var recognizers: [Int: GestureRecognizer] = [:]
    private var pressedDevice: Int?
    private var wants: @Sendable (Gesture) -> Bool = { _ in true }
    private var continues: @Sendable (Gesture) -> Bool = { _ in false }

    public init(tuning: Tuning = .init()) {
        self.tuning = tuning
    }

    public func setSensitivity(_ sensitivity: Double, cornerSize: Double = 0.10) {
        lock.withLock {
            tuning.sensitivity = sensitivity
            tuning.cornerSize = cornerSize
            for r in recognizers.values { r.tuning = tuning }
        }
    }

    /// The most fingers down on any trackpad right now.
    public var fingersDown: Int {
        lock.withLock { recognizers.values.map(\.fingersDown).max() ?? 0 }
    }

    public func process(device: Int, frame: TouchFrame) -> [GestureEvent] {
        lock.withLock {
            if let r = recognizers[device] { return r.process(frame) }
            let r = GestureRecognizer(tuning: tuning)
            r.wants = wants
            r.continues = continues
            recognizers[device] = r
            return r.process(frame)
        }
    }

    /// macOS reported a new pressure stage (0 released, 1 click, 2 force click). It does not say which trackpad,
    /// so the press belongs to the one with the most fingers on it when it starts, until it is released.
    public func pressure(_ stage: Int) -> [GestureEvent] {
        lock.withLock {
            if pressedDevice == nil, stage > 0 {
                pressedDevice = recognizers.max { $0.value.fingersDown < $1.value.fingersDown }?.key
            }
            let events = pressedDevice.flatMap { recognizers[$0] }?.pressure(stage) ?? []
            if stage == 0 { pressedDevice = nil }
            return events
        }
    }

    /// Which gestures are bound; see `GestureRecognizer.wants`. `continues`: gestures some chained binding follows.
    public func setWants(_ wants: @escaping @Sendable (Gesture) -> Bool,
                         continues: @escaping @Sendable (Gesture) -> Bool = { _ in false }) {
        lock.withLock {
            self.wants = wants
            self.continues = continues
            for r in recognizers.values {
                r.wants = wants
                r.continues = continues
            }
        }
    }

    /// Drops all state, e.g. after the device list changed.
    public func reset() {
        lock.withLock {
            recognizers = [:]
            pressedDevice = nil
        }
    }
}

public enum Dispatch: Equatable, Sendable {
    case run(Action)
    case adjust(AdjustTarget, Double)
}

public enum Dispatcher {
    /// What to do for a recognised gesture. A continuous event only drives an adjust binding and a discrete
    /// one never does; the editor warns about such bindings, here they are simply ignored.
    public static func dispatch(_ event: GestureEvent, bindings: [Binding], modifiers: Modifiers, app: String?,
                                places: Set<Place> = []) -> Dispatch? {
        guard let binding = BindingResolver.resolve(bindings, gesture: event.gesture, after: event.after, modifiers: modifiers, app: app, places: places) else { return nil }
        switch (binding.action, event.delta) {
        case let (.adjust(target), delta?): return .adjust(target, delta)
        case (.adjust, nil), (_, _?): return nil
        case let (action, nil): return .run(action)
        }
    }
}

extension Modifiers {
    public init(_ flags: CGEventFlags) {
        self = []
        if flags.contains(.maskCommand) { insert(.command) }
        if flags.contains(.maskShift) { insert(.shift) }
        if flags.contains(.maskControl) { insert(.control) }
        if flags.contains(.maskAlternate) { insert(.option) }
    }
}
