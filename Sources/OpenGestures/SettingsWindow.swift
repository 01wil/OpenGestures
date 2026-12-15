// SPDX-License-Identifier: GPL-3.0-or-later

import AppCore
import AppKit
import Config
import Localization
import Model
import SwiftUI

/// The app's own pages in the sidebar, below the gesture categories.
enum Pane: String, CaseIterable, Hashable {
    case gestures, general, permissions, about

    var title: String {
        switch self {
        case .gestures: L10n.t("Gestures")
        case .general: L10n.t("General")
        case .permissions: L10n.t("Permissions")
        case .about: L10n.t("About")
        }
    }

    var symbol: String {
        switch self {
        case .gestures: "hand.draw"
        case .general: "gearshape"
        case .permissions: "lock"
        case .about: "info.circle"
        }
    }
}

/// Gestures grouped by what they are for. Shipped presets carry their group; gestures the user made are theirs.
enum GestureCategory: Hashable, CaseIterable {
    case all
    case preset(Preset.Group)
    case custom

    static var allCases: [GestureCategory] { [.all] + Preset.Group.allCases.map(GestureCategory.preset) + [.custom] }

    /// Where a gesture is listed in All Gestures: its group, or Your Gestures when it fits none.
    static func of(_ b: GestureBinding) -> GestureCategory { Preset.group(of: b).map { .preset($0) } ?? .custom }

    /// Whether this page lists the gesture. Gestures the user made appear in their group and in Your Gestures.
    func contains(_ b: GestureBinding) -> Bool {
        switch self {
        case .all: true
        case .custom: Preset.preset(for: b.id) == nil
        case let .preset(g): Preset.group(of: b) == g
        }
    }

    var title: String {
        switch self {
        case .all: L10n.t("All Gestures")
        case .custom: L10n.t("Your Gestures")
        case let .preset(g):
            switch g {
            case .switching: L10n.t("Switching")
            case .titleBar: L10n.t("Title Bar")
            case .fullScreen: L10n.t("Full Screen")
            case .layout: L10n.t("Window Layout")
            case .clicks: L10n.t("Clicks")
            case .music: L10n.t("Music & Video")
            case .tabs: L10n.t("Tabs")
            case .levels: L10n.t("Volume & Brightness")
            case .screenshots: L10n.t("Screenshots")
            case .system: L10n.t("Lock & Sleep")
            case .dock: L10n.t("Dock")
            case .menuBar: L10n.t("Menu Bar")
            }
        }
    }

    var symbol: String {
        switch self {
        case .all: "square.grid.2x2"
        case .custom: "hand.draw"
        case let .preset(g):
            switch g {
            case .switching: "rectangle.on.rectangle"
            case .titleBar: "macwindow"
            case .fullScreen: "arrow.up.left.and.arrow.down.right"
            case .layout: "rectangle.split.2x1"
            case .clicks: "cursorarrow.click"
            case .music: "music.note"
            case .tabs: "rectangle.stack"
            case .levels: "speaker.wave.2"
            case .screenshots: "camera.viewfinder"
            case .system: "moon"
            case .dock: "dock.rectangle"
            case .menuBar: "menubar.rectangle"
            }
        }
    }

    /// One line under the section title, saying what the group is for when it is not obvious.
    var note: String? {
        switch self {
        case .preset(.titleBar): L10n.t("Point at the empty part of a window’s title bar, then use two fingers. It works on any window, not just the front one. Keep your fingers down and swipe on to reach a quarter.")
        case .preset(.layout): L10n.t("After a five-finger swipe to one side, keep your fingers down and swipe up or down for a quarter.")
        case .preset(.fullScreen): L10n.t("These work while the front window is in full screen.")
        case .preset(.music): L10n.t("Rest two fingers and tap beside them to skip, between them to play or pause. They go straight to Music, even after a video played in a browser.")
        case .preset(.tabs): L10n.t("With the pointer over a browser window, rest one finger and tap beside it to switch tabs.")
        case .preset(.dock): L10n.t("Point at an app’s icon in the Dock, then use two fingers.")
        case .preset(.menuBar): L10n.t("Point at an empty part of the menu bar, then use two fingers.")
        case .preset(.system): L10n.t("Set up but off, so they never surprise you.")
        default: nil
        }
    }
}

enum SidebarItem: Hashable {
    case gestures(GestureCategory)
    case pane(Pane)
}

@MainActor @Observable
final class SettingsNavigation {
    var selection: SidebarItem? = .gestures(.all)
}

@MainActor
final class SettingsWindowController {
    private static let frameName = "OpenGesturesSettings"
    let window: NSWindow
    let navigation = SettingsNavigation()

    init(model: AppModel) {
        let host = NSHostingController(rootView: SettingsRoot().environment(model).environment(navigation))
        host.sizingOptions = []
        host.preferredContentSize = Design.windowSize
        window = NSWindow(contentViewController: host)
        window.title = "OpenGestures"
        window.styleMask = [.titled, .closable, .miniaturizable, .resizable, .fullSizeContentView]
        window.toolbarStyle = .unified
        window.titlebarSeparatorStyle = .none
        window.isReleasedWhenClosed = false
        window.contentMinSize = Design.windowMinSize
        window.setContentSize(Design.windowSize)
        if !window.setFrameUsingName(Self.frameName) { window.center() }
        window.setFrameAutosaveName(Self.frameName)
    }

    func show(_ pane: Pane?) {
        if let pane { navigation.selection = pane == .gestures ? .gestures(.all) : .pane(pane) }
        NSApp.activate()
        window.makeKeyAndOrderFront(nil)
    }
}

struct SettingsRoot: View {
    @Environment(AppModel.self) private var model
    @Environment(SettingsNavigation.self) private var navigation

    var body: some View {
        @Bindable var navigation = navigation
        let split = NavigationSplitView {
            List(selection: $navigation.selection) {
                Section(L10n.t("Gestures")) {
                    ForEach(visibleCategories, id: \.self) { category in
                        Label(category.title, systemImage: category.symbol)
                            .badge(count(category))
                            .tag(SidebarItem.gestures(category))
                    }
                }
                .collapsible(false)
                Section {
                    ForEach([Pane.general, .permissions, .about], id: \.self) { pane in
                        Label {
                            Text(pane.title)
                        } icon: {
                            Image(systemName: pane.symbol)
                        }
                        .badge(pane == .permissions && !model.accessibilityGranted ? Text("!") : nil)
                        .tag(SidebarItem.pane(pane))
                    }
                }
            }
            .navigationSplitViewColumnWidth(min: Design.sidebarWidth, ideal: Design.sidebarWidth)
        } detail: {
            switch navigation.selection ?? .gestures(.all) {
            case let .gestures(category): GestureList(category: category)
            case .pane(.general): GeneralPane()
            case .pane(.permissions): PermissionsPane()
            case .pane(.about): AboutPane()
            case .pane(.gestures): GestureList(category: .all)
            }
        }
        .softScrollEdges()
        split.frame(minWidth: Design.windowMinSize.width, idealWidth: Design.windowSize.width,
                    minHeight: Design.windowMinSize.height, idealHeight: Design.windowSize.height)
    }

    /// Categories with at least one gesture, so the sidebar never lists empty pages.
    private var visibleCategories: [GestureCategory] {
        GestureCategory.allCases.filter { c in c == .all || model.config.bindings.contains(where: c.contains) }
    }

    /// Switched-on gestures in a category.
    private func count(_ category: GestureCategory) -> Int {
        model.config.bindings.filter { $0.enabled && category.contains($0) }.count
    }
}
