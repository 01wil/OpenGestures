// SPDX-License-Identifier: GPL-3.0-or-later

#if DEBUG
import AppKit
import ImageIO
import Config
import Model
import SwiftUI

extension AppDelegate {
    /// Design review without Screen Recording permission: with OG_SNAPSHOT_DIR set, renders every settings
    /// pane, the binding editor and the onboarding window in light and dark mode to PNG files there, then quits.
    func snapshotIfRequested() {
        if let dir = ProcessInfo.processInfo.environment["OG_GIF_DIR"] {
            Self.renderGIFs(to: dir)
            NSApp.terminate(nil)
            return
        }
        guard let dir = ProcessInfo.processInfo.environment["OG_SNAPSHOT_DIR"] else { return }
        // A regular app can become active, so windows render as key (accent-coloured switches, not grey).
        NSApp.setActivationPolicy(.regular)
        NSApp.activate()
        let samples: [(String, GestureBinding)] = [
            ("editor", model.config.bindings.first { $0.after != nil && $0.place == .titleBar }),
            ("editor-shortcut", GestureBinding(gesture: .swipe(fingers: 3, direction: .down), action: .keyboardShortcut(KeyCombo(key: "t", modifiers: [.command, .shift])))),
            ("editor-slide", model.config.bindings.first { $0.gesture.isContinuous }),
            ("editor-tiptap", GestureBinding(gesture: .tipTap(side: .middle, resting: 2), action: .playback(.playPause, app: "com.apple.Music"))),
        ].compactMap { name, binding in binding.map { (name, $0) } }
        let editors = samples.map { name, binding in
            let window = NSWindow(contentViewController: NSHostingController(rootView: GestureEditor(binding: binding, isNew: false).environment(model)))
            window.title = "Edit Gesture"
            return (name, window)
        }
        let ideas = model.config.bindings.filter { !$0.enabled && Preset.preset(for: $0.id) != nil }
        let whatsNew = NSWindow(contentViewController: NSHostingController(rootView: WhatsNewView(added: ideas) {}.environment(model)))
        whatsNew.title = "What’s New in OpenGestures"
        let pages: [(String, SidebarItem)] = [
            ("all", .gestures(.all)), ("switching", .gestures(.preset(.switching))), ("titlebar", .gestures(.preset(.titleBar))), ("fullscreen", .gestures(.preset(.fullScreen))), ("music", .gestures(.preset(.music))), ("tabs", .gestures(.preset(.tabs))), ("general", .pane(.general)),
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
                    editor.setContentSize(NSSize(width: Design.sheetWidth, height: name == "editor-tiptap" ? 540 : editor.contentLayoutRect.height))
                    editor.makeKeyAndOrderFront(nil)
                    try? await Task.sleep(for: .milliseconds(500))
                    Self.write(editor, to: "\(dir)/\(name)-\(suffix).png", chrome: false)
                    editor.orderOut(nil)
                }
                for (name, item) in pages {
                    settings.navigation.selection = item
                    settings.show(nil)
                    NSRunningApplication.current.activate(options: [.activateAllWindows])
                    settings.window?.makeKeyAndOrderFront(nil)
                    try? await Task.sleep(for: .milliseconds(900))
                    if let window = settings.window { Self.write(window, to: "\(dir)/settings-\(name)-\(suffix).png") }
                }
            }
            NSApp.terminate(nil)
        }
    }

    /// The README's animated gesture drawings, light and dark, on GitHub's page colours.
    private static func renderGIFs(to dir: String) {
        let items: [(String, TrackpadGesture, TrackpadGesture?)] = [
            ("swipe-4-left", .swipe(fingers: 4, direction: .left), nil),
            ("titlebar-quarter", .swipe(fingers: 2, direction: .up), .swipe(fingers: 2, direction: .left)),
            ("five-finger-quarter", .swipe(fingers: 5, direction: .down), .swipe(fingers: 5, direction: .right)),
            ("force-click-3", .forceClick(fingers: 3), nil),
            ("edge-slide", .edgeSlide(edge: .right), nil),
            ("tiptap", .tipTap(side: .right, resting: 2), nil),
            ("corner-force-click", .cornerForceClick(corner: .topRight), nil),
            ("tap-3", .tap(fingers: 3), nil),
        ]
        for (name, gesture, after) in items {
            for (scheme, suffix, background) in [(ColorScheme.light, "light", Color.white), (.dark, "dark", Color(red: 13 / 255, green: 17 / 255, blue: 23 / 255))] {
                let length = after == nil ? Choreography.loop : Choreography.loop * 1.6
                let fps = 25.0
                let frames = (0..<Int(length * fps)).compactMap { i -> CGImage? in
                    let view = GestureDrawing(gesture: gesture, after: after, style: .stage, time: Double(i) / fps)
                        .padding(8)
                        .background(background)
                        .environment(\.colorScheme, scheme)
                        .tint(.accentColor)
                    let renderer = ImageRenderer(content: view)
                    renderer.scale = 2
                    return renderer.cgImage
                }
                let url = URL(fileURLWithPath: "\(dir)/\(name)-\(suffix).gif") as CFURL
                guard let gif = CGImageDestinationCreateWithURL(url, "com.compuserve.gif" as CFString, frames.count, nil) else { continue }
                CGImageDestinationSetProperties(gif, [kCGImagePropertyGIFDictionary: [kCGImagePropertyGIFLoopCount: 0]] as CFDictionary)
                for frame in frames {
                    CGImageDestinationAddImage(gif, frame, [kCGImagePropertyGIFDictionary: [kCGImagePropertyGIFDelayTime: 1 / fps]] as CFDictionary)
                }
                CGImageDestinationFinalize(gif)
            }
        }
    }

    /// `chrome: false` crops the title bar off: the editor is a sheet in the real app and has none.
    private static func write(_ window: NSWindow, to path: String, chrome: Bool = true) {
        // With OG_CAPTURE_DIR set, a helper outside the app takes the shot: the app asks in <dir>/request and waits
        // until the helper removes it. Lets a bundle opened through Launch Services (so its windows are active) be
        // captured by a terminal that has Screen Recording.
        if let dir = ProcessInfo.processInfo.environment["OG_CAPTURE_DIR"] {
            let request = URL(fileURLWithPath: dir).appendingPathComponent("request")
            try? "\(path)\n\(window.windowNumber)".write(to: request, atomically: true, encoding: .utf8)
            let deadline = Date().addingTimeInterval(15)
            while FileManager.default.fileExists(atPath: request.path), Date() < deadline {
                RunLoop.current.run(until: Date().addingTimeInterval(0.05))
            }
            // A sheet has no title bar: crop the stand-in window's.
            if !chrome, let source = CGImageSourceCreateWithURL(URL(fileURLWithPath: path) as CFURL, nil),
               let image = CGImageSourceCreateImageAtIndex(source, 0, nil) {
                let scale = CGFloat(image.height) / window.frame.height
                let bar = Int(((window.frame.height - window.contentLayoutRect.height) * scale).rounded())
                if let cropped = image.cropping(to: CGRect(x: 0, y: bar, width: image.width, height: image.height - bar)) {
                    try? NSBitmapImageRep(cgImage: cropped).representation(using: .png, properties: [:])?.write(to: URL(fileURLWithPath: path))
                }
            }
            return
        }
        // With OG_SCREEN_CAPTURE set, the real on-screen window, glass and all (needs Screen Recording).
        if ProcessInfo.processInfo.environment["OG_SCREEN_CAPTURE"] != nil {
            let p = Process()
            p.executableURL = URL(fileURLWithPath: "/usr/sbin/screencapture")
            p.arguments = ["-x", "-o", "-l", "\(window.windowNumber)", path]
            try? p.run()
            p.waitUntilExit()
            return
        }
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
