// SPDX-License-Identifier: GPL-3.0-or-later

import AppKit
import SwiftUI

/// A small label near the pointer naming the action that just ran. Never takes focus or clicks.
@MainActor
final class Feedback {
    private var panel: NSPanel?
    private var hide: DispatchWorkItem?

    func show(_ title: String, symbol: String) {
        let panel = self.panel ?? make()
        self.panel = panel
        let host = NSHostingView(rootView: FeedbackLabel(title: title, symbol: symbol))
        panel.contentView = host
        let size = host.fittingSize
        let mouse = NSEvent.mouseLocation
        var origin = CGPoint(x: mouse.x + 16, y: mouse.y - size.height - 16)
        if let screen = NSScreen.screens.first(where: { NSMouseInRect(mouse, $0.frame, false) }) {
            origin.x = min(max(origin.x, screen.visibleFrame.minX), screen.visibleFrame.maxX - size.width)
            origin.y = min(max(origin.y, screen.visibleFrame.minY), screen.visibleFrame.maxY - size.height)
        }
        panel.setFrame(CGRect(origin: origin, size: size), display: true)
        panel.orderFrontRegardless()
        let reduce = NSWorkspace.shared.accessibilityDisplayShouldReduceMotion
        NSAnimationContext.runAnimationGroup { $0.duration = reduce ? 0 : Design.feedbackIn; panel.animator().alphaValue = 1 }
        hide?.cancel()
        let work = DispatchWorkItem { [weak self] in
            MainActor.assumeIsolated {
                guard let panel = self?.panel else { return }
                NSAnimationContext.runAnimationGroup { $0.duration = Design.feedbackOut; panel.animator().alphaValue = 0 } completionHandler: {
                    MainActor.assumeIsolated { if panel.alphaValue == 0 { panel.orderOut(nil) } }
                }
            }
        }
        hide = work
        DispatchQueue.main.asyncAfter(deadline: .now() + Design.feedbackIn + Design.feedbackHold, execute: work)
    }

    private func make() -> NSPanel {
        let p = NSPanel(contentRect: .zero, styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: true)
        p.isFloatingPanel = true
        p.level = .statusBar
        p.backgroundColor = .clear
        p.isOpaque = false
        p.hasShadow = false
        p.ignoresMouseEvents = true
        p.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .transient, .ignoresCycle]
        p.alphaValue = 0
        return p
    }
}

private struct FeedbackLabel: View {
    let title: String
    let symbol: String

    var body: some View {
        Label(title, systemImage: symbol)
            .font(.callout.weight(.medium))
            .padding(.horizontal, 10)
            .padding(.vertical, 6)
            .background(.regularMaterial, in: Capsule())
            .overlay(Capsule().strokeBorder(.separator, lineWidth: 0.5))
            .padding(4)
            .fixedSize()
    }
}
