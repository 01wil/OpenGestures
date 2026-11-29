// SPDX-License-Identifier: GPL-3.0-or-later
// Title-bar classification follows DockDoor's window gesture zones (GPL-3.0), rewritten.
import AppKit
import Model

/// What is under the pointer, for bindings limited to a place.
public struct PlaceHit {
    public var places: Set<Place> = []
    /// The window whose title bar is under the pointer.
    public var window: (element: AXUIElement, pid: pid_t)?
    /// The running app whose Dock icon is under the pointer, and the icon itself.
    public var dockApp: pid_t?
    public var dockItem: AXUIElement?

    public init() {}
}

/// Pure: whether an Accessibility hit inside a window is on its title bar. `chain` runs from the element that
/// was hit up to (not including) the window, as (role, subrole) pairs.
public enum TitleBar {
    /// Taller than any title bar plus toolbar; points below it are never checked with Accessibility.
    public static let maxDepth: CGFloat = 96
    /// The plain title bar's height.
    public static let height: CGFloat = 28

    static let interactive: Set<String> = [
        "AXButton", "AXTextField", "AXSlider", "AXScrollBar", "AXComboBox", "AXPopUpButton", "AXCheckBox",
        "AXMenuButton", "AXRadioButton", "AXIncrementor", "AXDisclosureTriangle", "AXLink", "AXSegmentedControl",
    ]
    static let content: Set<String> = [
        "AXScrollArea", "AXTable", "AXOutline", "AXList", "AXWebArea", "AXTextArea", "AXBrowser", "AXCollection",
    ]

    public static func contains(chain: [(role: String, subrole: String?)], depth: CGFloat, windowSubrole: String?) -> Bool {
        guard windowSubrole == nil || ["AXStandardWindow", "AXDialog"].contains(windowSubrole!), depth >= 0, depth <= maxDepth
        else { return false }
        // Tabs, buttons and fields keep their own behaviour (a tab strip still scrolls).
        if let first = chain.first, interactive.contains(first.role) { return false }
        if chain.contains(where: { content.contains($0.role) }) { return false }
        if chain.contains(where: { $0.role == "AXToolbar" || $0.role == "AXTabGroup" }) { return true }
        return depth <= height
    }
}

@MainActor
public enum PlaceProbe {
    /// Looks only for `wanted` places, cheapest checks first. `point` is in global top-left coordinates.
    public static func probe(_ wanted: Set<Place>, at point: CGPoint) -> PlaceHit {
        var hit = PlaceHit()
        guard AX.trusted, !wanted.isEmpty else { return hit }
        if wanted.contains(.menuBar), onMenuBar(point) { hit.places.insert(.menuBar) }
        if wanted.contains(.dock), let (pid, item) = dockItem(at: point) {
            hit.places.insert(.dock)
            hit.dockApp = pid
            hit.dockItem = item
        }
        if wanted.contains(.titleBar), hit.places.isEmpty, let w = titleBarWindow(at: point) {
            hit.places.insert(.titleBar)
            hit.window = w
        }
        if wanted.contains(.fullScreen), !hit.places.contains(.dock), frontWindowIsFullScreen() { hit.places.insert(.fullScreen) }
        return hit
    }

    /// Whether the focused window of the front app fills its screen in full-screen mode.
    static func frontWindowIsFullScreen() -> Bool {
        guard let app = NSWorkspace.shared.frontmostApplication, app.processIdentifier != ProcessInfo.processInfo.processIdentifier,
              let w = AX.focusedWindow(pid: app.processIdentifier) else { return false }
        return AX.value(w, "AXFullScreen") as? Bool == true
    }

    /// The topmost ordinary window under `p` (global top-left coordinates) that isn't ours: its number and owner.
    public static func window(at p: CGPoint) -> (id: CGWindowID, pid: pid_t)? {
        guard let w = topWindowInfo(at: p), let pid = w[kCGWindowOwnerPID as String] as? pid_t,
              let id = w[kCGWindowNumber as String] as? CGWindowID else { return nil }
        return (id, pid)
    }

    private static func topWindowInfo(at p: CGPoint) -> [String: Any]? {
        let me = ProcessInfo.processInfo.processIdentifier
        guard let list = CGWindowListCopyWindowInfo([.optionOnScreenOnly, .excludeDesktopElements], kCGNullWindowID) as? [[String: Any]],
              let top = list.first(where: { w in
                  guard (w[kCGWindowLayer as String] as? Int) == 0, (w[kCGWindowAlpha as String] as? Double ?? 1) > 0.01,
                        let b = w[kCGWindowBounds as String] as? [String: CGFloat] else { return false }
                  return CGRect(x: b["X"] ?? 0, y: b["Y"] ?? 0, width: b["Width"] ?? 0, height: b["Height"] ?? 0).contains(p)
              }),
              top[kCGWindowOwnerPID as String] as? pid_t != me
        else { return nil }
        return top
    }

    private static var primaryMaxY: CGFloat {
        (NSScreen.screens.first { $0.frame.origin == .zero } ?? NSScreen.screens.first)?.frame.maxY ?? 0
    }

    /// The band at the top of a screen that the menu bar takes (or would take when shown), minus status items.
    static func onMenuBar(_ p: CGPoint) -> Bool {
        let maxY = primaryMaxY
        for screen in NSScreen.screens {
            let top = maxY - screen.frame.maxY
            let band = max(screen.frame.maxY - screen.visibleFrame.maxY, NSStatusBar.system.thickness)
            guard p.x >= screen.frame.minX, p.x < screen.frame.maxX, p.y >= top, p.y < top + band else { continue }
            return !statusItem(at: p) && !menuItem(at: p)
        }
        return false
    }

    /// An app menu (File, Edit…) keeps its click; only the empty part of the menu bar is a place.
    private static func menuItem(at p: CGPoint) -> Bool {
        var element: AXUIElement?
        guard AXUIElementCopyElementAtPosition(AXUIElementCreateSystemWide(), Float(p.x), Float(p.y), &element) == .success,
              let element else { return false }
        return ["AXMenuBarItem", "AXMenuItem", "AXMenu"].contains(AX.value(element, kAXRoleAttribute) as? String ?? "")
    }

    private static func statusItem(at p: CGPoint) -> Bool {
        guard let list = CGWindowListCopyWindowInfo([.optionOnScreenOnly], kCGNullWindowID) as? [[String: Any]] else { return false }
        let level = Int(CGWindowLevelForKey(.statusWindow))
        return list.contains { w in
            guard (w[kCGWindowLayer as String] as? Int) == level, let b = w[kCGWindowBounds as String] as? [String: CGFloat] else { return false }
            return CGRect(x: b["X"] ?? 0, y: b["Y"] ?? 0, width: b["Width"] ?? 0, height: b["Height"] ?? 0).contains(p)
        }
    }

    static func dockItem(at p: CGPoint) -> (pid_t, AXUIElement)? {
        guard let dock = NSRunningApplication.runningApplications(withBundleIdentifier: "com.apple.dock").first else { return nil }
        var element: AXUIElement?
        guard AXUIElementCopyElementAtPosition(AX.application(dock.processIdentifier), Float(p.x), Float(p.y), &element) == .success,
              let item = element, AX.value(item, kAXSubroleAttribute) as? String == "AXApplicationDockItem",
              let frame = AX.frame(of: item), frame.contains(p),
              let url = AX.value(item, kAXURLAttribute) as? URL, let id = Bundle(url: url)?.bundleIdentifier,
              let app = NSRunningApplication.runningApplications(withBundleIdentifier: id).first else { return nil }
        // A hidden Dock still answers; the item must be on a screen.
        guard NSScreen.screens.contains(where: { DisplayGeometry.ax(fromAppKit: $0.frame, primaryMaxY: primaryMaxY).intersects(frame) })
        else { return nil }
        return (app.processIdentifier, item)
    }

    static func titleBarWindow(at p: CGPoint) -> (AXUIElement, pid_t)? {
        guard let top = topWindowInfo(at: p), let pid = top[kCGWindowOwnerPID as String] as? pid_t,
              let b = top[kCGWindowBounds as String] as? [String: CGFloat]
        else { return nil }
        let depth = p.y - (b["Y"] ?? 0)
        guard depth <= TitleBar.maxDepth else { return nil }
        let app = AX.application(pid)
        AXUIElementSetMessagingTimeout(app, 0.15)
        var element: AXUIElement?
        guard AXUIElementCopyElementAtPosition(app, Float(p.x), Float(p.y), &element) == .success, let hit = element else {
            // Hung or opaque app: geometry alone.
            guard depth <= TitleBar.height, let id = top[kCGWindowNumber as String] as? CGWindowID, let w = AX.window(id: id, pid: pid)
            else { return nil }
            return (w, pid)
        }
        var chain: [(role: String, subrole: String?)] = []
        var node: AXUIElement? = hit
        var window: AXUIElement?
        // A slow app must not hold a gesture up: the whole walk gets 0.2 s.
        let deadline = ProcessInfo.processInfo.systemUptime + 0.2
        for _ in 0..<8 where ProcessInfo.processInfo.systemUptime < deadline {
            guard let n = node, let role = AX.value(n, kAXRoleAttribute) as? String else { break }
            if role == kAXWindowRole as String { window = n; break }
            chain.append((role, AX.value(n, kAXSubroleAttribute) as? String))
            node = AX.element(n, kAXParentAttribute)
        }
        // A full-screen window's title bar counts while it shows, so a swipe down there can leave full screen.
        guard let w = window ?? AX.element(hit, kAXWindowAttribute),
              TitleBar.contains(chain: chain, depth: depth, windowSubrole: AX.value(w, kAXSubroleAttribute) as? String)
        else { return nil }
        return (w, pid)
    }
}
