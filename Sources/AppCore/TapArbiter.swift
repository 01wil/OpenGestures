// SPDX-License-Identifier: GPL-3.0-or-later

import Model

/// Holds a tap back while a double tap with the same fingers is still possible, but only when a double tap with
/// those fingers is bound; otherwise taps go through at once. `Context` travels with each event (e.g. the
/// modifier keys held when it happened).
public struct TapArbiter<Context> {
    /// From the end of the first tap: the recogniser's gap between taps plus the longest tap.
    public static var window: Double { 0.55 }

    private var pending: (event: GestureEvent, context: Context, deadline: Double)?

    public init() {}

    /// When `flush` should be called next, if a tap is waiting.
    public var deadline: Double? { pending?.deadline }

    /// The events to dispatch now, in order.
    public mutating func feed(_ events: [GestureEvent], context: Context, at now: Double,
                              wantsDoubleTap: (Int) -> Bool) -> [(GestureEvent, Context)] {
        var out = flush(at: now)
        for event in events {
            switch event.gesture {
            case let .tap(n) where wantsDoubleTap(n):
                out += release()
                pending = (event, context, now + Self.window)
            case let .doubleTap(n):
                if case .tap(n)? = pending?.event.gesture { pending = nil } else { out += release() }
                // Unbound, a second tap is just another tap.
                out.append((wantsDoubleTap(n) ? event : GestureEvent(.tap(fingers: n)), context))
            default:
                out += release()
                out.append((event, context))
            }
        }
        return out
    }

    /// The waiting tap once its double-tap window has passed.
    public mutating func flush(at now: Double) -> [(GestureEvent, Context)] {
        guard let p = pending, now >= p.deadline else { return [] }
        pending = nil
        return [(p.event, p.context)]
    }

    public mutating func reset() { pending = nil }

    private mutating func release() -> [(GestureEvent, Context)] {
        defer { pending = nil }
        return pending.map { [($0.event, $0.context)] } ?? []
    }
}
