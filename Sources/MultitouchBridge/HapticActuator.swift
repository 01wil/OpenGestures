// SPDX-License-Identifier: GPL-3.0-or-later

import CMultitouch
import Foundation
import Model

/// Plays a haptic tap through the trackpad actuator directly. `NSHapticFeedbackManager` is a silent no-op for
/// a menu-bar accessory app (the system only honours it for the active app), so the MultitouchSupport
/// actuator API the touch stream already uses is called. Missing symbols or a device without an actuator
/// simply mean no feedback.
public final class HapticActuator: @unchecked Sendable {
    public static let shared = HapticActuator()

    private let lock = NSLock()
    private var actuators: [MTActuatorRef] = []
    private var opened = false

    private init() {}

    /// Plays the feedback preset: one or more short actuator pulses (the system's own ids come from
    /// `__tpad_act_plist`). Returns false when no actuator could be opened, so the caller can fall back
    /// to `NSHapticFeedbackManager`.
    @discardableResult
    public func play(_ strength: HapticFeedback) -> Bool {
        lock.withLock {
            if !opened {
                actuators = openActuators()
                opened = true
            }
            guard !actuators.isEmpty else { return false }
            for (index, id) in strength.actuationPulses.enumerated() {
                if index > 0 { usleep(40_000) }
                let results = actuators.map { MTActuatorActuate($0, id, 0, 0, 0) }
                if results.contains(where: { $0 != 0 }) {
                    // Sleep can leave an actuator stale: the next call enumerates and opens current devices again.
                    closeActuators()
                    return false
                }
            }
            return true
        }
    }

    /// Drops the opened actuators after devices changed, so the next play rediscovers them.
    public func reset() {
        lock.withLock { closeActuators() }
    }

    private func openActuators() -> [MTActuatorRef] {
        let list = MTDeviceCreateList().takeRetainedValue() as [AnyObject]
        var result: [MTActuatorRef] = []
        for device in list {
            let ref = Unmanaged.passUnretained(device).toOpaque()
            var deviceID: UInt64 = 0
            guard MTDeviceGetDeviceID(ref, &deviceID) == 0,
                  let actuator = MTActuatorCreateFromDeviceID(deviceID) else { continue }
            if MTActuatorOpen(actuator) == 0 { result.append(actuator) }
        }
        return result
    }

    private func closeActuators() {
        for actuator in actuators { MTActuatorClose(actuator) }
        actuators = []
        opened = false
    }
}
