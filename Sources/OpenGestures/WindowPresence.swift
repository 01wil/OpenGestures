// SPDX-License-Identifier: GPL-3.0-or-later

import AppKit

/// A menu bar app is left out of Command-Tab and window switchers. While one of its windows is open (settings,
/// welcome, What's New), OpenGestures becomes a regular app so the window can be found again; when the last
/// one closes it goes back to the menu bar.
@MainActor
final class WindowPresence {
    private var observers: [NSObjectProtocol] = []

    func start() {
        let center = NotificationCenter.default
        observers = [
            center.addObserver(forName: NSWindow.didBecomeKeyNotification, object: nil, queue: .main) { note in
                let appearing = note.object as? NSWindow
                MainActor.assumeIsolated { Self.update(appearing: appearing) }
            },
            center.addObserver(forName: NSWindow.willCloseNotification, object: nil, queue: .main) { note in
                let closing = note.object as? NSWindow
                MainActor.assumeIsolated { Self.update(closing: closing) }
            },
        ]
    }

    /// Titled windows only: the feedback label and the status item are not windows a person switches to.
    private static func counts(_ w: NSWindow) -> Bool { w.styleMask.contains(.titled) && !(w is NSPanel) }

    private static func update(appearing: NSWindow? = nil, closing: NSWindow? = nil) {
        let open = NSApp.windows.contains { w in
            w !== closing && counts(w) && (w.isVisible || w.isMiniaturized || w === appearing)
        }
        let policy: NSApplication.ActivationPolicy = open ? .regular : .accessory
        guard NSApp.activationPolicy() != policy else { return }
        NSApp.setActivationPolicy(policy)
        // Becoming regular can leave the app behind the window that was in front; bring the new window forward.
        if policy == .regular, let appearing {
            NSApp.activate()
            appearing.makeKeyAndOrderFront(nil)
        }
    }
}
