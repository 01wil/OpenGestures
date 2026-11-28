// SPDX-License-Identifier: GPL-3.0-or-later

#if DEBUG
import AppKit
import Config
import Model
import SwiftUI

extension AppDelegate {
    /// Design review without Screen Recording permission: with OG_SNAPSHOT_DIR set, renders every settings
    /// pane, the binding editor and the onboarding window in light and dark mode to PNG files there, then quits.
    func snapshotIfRequested() {
        guard let dir = ProcessInfo.processInfo.environment["OG_SNAPSHOT_DIR"] else { return }
        let samples: [(String, GestureBinding)] = [
            ("editor", model.config.bindings.first { $0.after != nil && $0.place == .titleBar }),
            ("editor-shortcut", GestureBinding(gesture: .swipe(fingers: 3, direction: .down), action: .keyboardShortcut(KeyCombo(key: "t", modifiers: [.command, .shift])))),
            ("editor-slide", model.config.bindings.first { $0.gesture.isContinuous }),
        ].compactMap { name, binding in binding.map { (name, $0) } }
        let editors = samples.map { name, binding in
            (name, NSWindow(contentViewController: NSHostingController(rootView: GestureEditor(binding: binding, isNew: false).environment(model))))
        }
        let ideas = model.config.bindings.filter { !$0.enabled && Preset.preset(for: $0.id) != nil }
        let whatsNew = NSWindow(contentViewController: NSHostingController(rootView: WhatsNewView(added: ideas) {}.environment(model)))
        let pages: [(String, SidebarItem)] = [
            ("all", .gestures(.all)), ("titlebar", .gestures(.preset(.titleBar))), ("general", .pane(.general)),
            ("permissions", .pane(.permissions)), ("about", .pane(.about)),
        ]
        Task {
            for (name, suffix) in [(NSAppearance.Name.aqua, "light"), (.darkAqua, "dark")] {
                NSApp.appearance = NSAppearance(named: name)
                if let onboarding {
                    try? await Task.sleep(for: .milliseconds(500))
                    Self.write(onboarding, to: "\(dir)/onboarding-\(suffix).png")
                }
                whatsNew.orderFront(nil)
                try? await Task.sleep(for: .milliseconds(700))
                Self.write(whatsNew, to: "\(dir)/whatsnew-\(suffix).png")
                whatsNew.orderOut(nil)
                for (name, editor) in editors {
                    editor.orderFront(nil)
                    try? await Task.sleep(for: .milliseconds(500))
                    Self.write(editor, to: "\(dir)/\(name)-\(suffix).png", chrome: false)
                    editor.orderOut(nil)
                }
                for (name, item) in pages {
                    settings.navigation.selection = item
                    settings.show(nil)
                    try? await Task.sleep(for: .milliseconds(900))
                    Self.write(settings.window, to: "\(dir)/settings-\(name)-\(suffix).png")
                }
            }
            NSApp.terminate(nil)
        }
    }

    /// `chrome: false` crops the title bar off: the editor is a sheet in the real app and has none.
    private static func write(_ window: NSWindow, to path: String, chrome: Bool = true) {
        guard let view = window.contentView?.superview,
              let rep = view.bitmapImageRepForCachingDisplay(in: view.bounds) else { return }
        view.cacheDisplay(in: view.bounds, to: rep)
        var output = rep
        if !chrome, let image = rep.cgImage {
            let scale = CGFloat(rep.pixelsHigh) / view.bounds.height
            let bar = Int(((view.bounds.height - (window.contentView?.frame.height ?? 0)) * scale).rounded()) + 2  // + the divider line
            if let cropped = image.cropping(to: CGRect(x: 0, y: bar, width: image.width, height: image.height - bar)) {
                output = NSBitmapImageRep(cgImage: cropped)
            }
        }
        try? output.representation(using: .png, properties: [:])?.write(to: URL(fileURLWithPath: path))
    }
}
#endif
