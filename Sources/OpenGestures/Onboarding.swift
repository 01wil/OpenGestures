// SPDX-License-Identifier: GPL-3.0-or-later

import AppKit
import Config
import Model
import SwiftUI

struct OnboardingView: View {
    enum Step { case welcome, permission, tryIt, conflict }

    @Environment(AppModel.self) private var model
    let done: () -> Void
    @ViewState private var index = 0

    init(done: @escaping () -> Void) { self.done = done }

    /// Clashes of the user's own gestures with macOS gestures that are switched on.
    private var conflicts: [String] { SystemGestureConflicts.findOnThisMac(model.config.bindings).map(\.message) }

    var body: some View {
        let conflicts = conflicts
        let steps: [Step] = [.welcome, .permission, .tryIt] + (conflicts.isEmpty ? [] : [.conflict])
        let index = min(index, steps.count - 1)
        let last = index == steps.count - 1
        VStack(spacing: Design.spacing) {
            Spacer()
            switch steps[index] {
            case .welcome: welcome
            case .permission: permission
            case .tryIt: TryIt()
            case .conflict: conflict(conflicts)
            }
            Spacer()
            HStack {
                if !last { Button("Skip", action: done) }
                Spacer()
                if index > 0 { Button("Back") { self.index = index - 1 } }
                Button(last ? "Done" : "Continue") { if last { done() } else { self.index = index + 1 } }
                    .keyboardShortcut(.defaultAction)
            }
        }
        .padding()
        .frame(width: Design.onboardingSize.width, height: Design.onboardingSize.height)
        .onDisappear { model.engine.observeTouches(nil) }
    }

    private func header(_ symbol: String, _ title: String) -> some View {
        VStack(spacing: Design.spacing) {
            Image(systemName: symbol).font(.largeTitle).foregroundStyle(.tint)
            Text(title).font(.title2).bold()
        }
    }

    private var welcome: some View {
        VStack(spacing: Design.spacing * 1.5) {
            Showcase()
            Text("Welcome to OpenGestures").font(.title2).bold()
            Text("Your trackpad, doing what you want. Many gestures already work, and Settings shows each one moving.")
                .foregroundStyle(.secondary)
                .frame(maxWidth: 380)
        }
        .multilineTextAlignment(.center)
    }

    private var permission: some View {
        VStack(spacing: Design.spacing) {
            header("lock", "Allow Accessibility")
            Text("OpenGestures needs Accessibility access to switch and move windows and to send keys.")
                .foregroundStyle(.secondary)
            AccessibilityStatus()
            if !model.accessibilityGranted {
                Button("Allow Access…", action: System.requestAccessibility)
            }
        }
        .multilineTextAlignment(.center)
    }

    private func conflict(_ messages: [String]) -> some View {
        VStack(spacing: Design.spacing) {
            header("exclamationmark.triangle", "macOS Uses These Gestures Too")
            VStack(spacing: Design.spacing * 1.5) {
                ForEach(messages, id: \.self) { Text($0).fixedSize(horizontal: false, vertical: true) }
            }
            Text("When both are on, both happen. You can turn the macOS gesture off in Trackpad settings.")
                .foregroundStyle(.secondary)
                .padding(.top, Design.spacing)
            Button("Open Trackpad Settings…") { NSWorkspace.shared.open(System.trackpadSettings) }
                .padding(.top, Design.spacing)
        }
        .multilineTextAlignment(.center)
    }
}

/// A few of the default gestures in turn, each with what it does.
private struct Showcase: View {
    private static let items: [(TrackpadGesture, TrackpadGesture?, String)] = [
        (.swipe(fingers: 4, direction: .left), nil, "Previous window"),
        (.swipe(fingers: 2, direction: .left), nil, "Left half, from a title bar"),
        (.swipe(fingers: 5, direction: .down), .swipe(fingers: 5, direction: .right), "Bottom-right quarter"),
        (.tap(fingers: 3), nil, "Middle click"),
        (.edgeSlide(edge: .right), nil, "Volume"),
        (.forceClick(fingers: 5), nil, "Screenshot of a selection"),
    ]

    var body: some View {
        TimelineView(.periodic(from: .now, by: Choreography.loop * 1.6)) { context in
            let i = Int(context.date.timeIntervalSinceReferenceDate / (Choreography.loop * 1.6)) % Self.items.count
            let item = Self.items[i]
            VStack(spacing: Design.spacing) {
                GestureDrawing(gesture: item.0, after: item.1, style: .stage)
                    .id(i)
                    .transition(.opacity)
                Text(item.2).font(.headline).id("caption\(i)").transition(.opacity)
            }
            .animation(.easeInOut(duration: 0.3), value: i)
        }
    }
}

/// The user's own fingers on the drawing: what Settings shows while you perform a gesture.
private struct TryIt: View {
    @Environment(AppModel.self) private var model
    @ViewState private var touches: [Touch] = []

    var body: some View {
        VStack(spacing: Design.spacing * 1.5) {
            GestureDrawing(gesture: .tap(fingers: 1), live: touches, style: .stage)
            Text("Try it").font(.title2).bold()
            Text(touches.isEmpty ? "Put a few fingers on your trackpad." : "That’s you. Swipe left with four fingers to go to your previous window.")
                .foregroundStyle(.secondary)
                .frame(maxWidth: 380)
            Toggle("Check for new versions once a day", isOn: .init(get: { model.config.settings.checkForUpdates },
                                                               set: { on in model.update { $0.settings.checkForUpdates = on } }))
                .toggleStyle(.checkbox)
                .foregroundStyle(.secondary)
                .help("OpenGestures asks GitHub for the latest release. Nothing about you or your Mac is sent.")
                .padding(.top, Design.spacing)
        }
        .multilineTextAlignment(.center)
        .onAppear { model.engine.observeTouches { touches = $0 } }
        .onDisappear { model.engine.observeTouches(nil) }
    }
}
