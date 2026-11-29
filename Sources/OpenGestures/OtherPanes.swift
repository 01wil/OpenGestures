// SPDX-License-Identifier: GPL-3.0-or-later

import AppCore
import AppKit
import Config
import ServiceManagement
import SwiftUI

struct GeneralPane: View {
    @Environment(AppModel.self) private var model
    /// While a slider is dragged; written to the config when it is let go, not on every step.
    @ViewState private var precision: Double?
    @ViewState private var corner: Double?

    var body: some View {
        Form {
            Section {
                Toggle(isOn: setting(\.enabled)) {
                    Text("Gestures on")
                    Text("Pause every gesture at once. The menu bar icon has the same switch.")
                }
                Toggle("Launch at login", isOn: launchAtLogin)
                if let login = model.loginItem {
                    if let error = login.error {
                        Text("Couldn’t change launch at login: \(error)").foregroundStyle(.red)
                    }
                    if login.status == .requiresApproval {
                        LabeledContent {
                            Button("Open Login Items…") { SMAppService.openSystemSettingsLoginItems() }
                        } label: {
                            Text("Requires approval in System Settings › General › Login Items.").foregroundStyle(.orange)
                        }
                    }
                }
                Toggle(isOn: setting(\.showMenuBarIcon)) {
                    Text("Show menu bar icon")
                    Text("When hidden, open OpenGestures again to get here.")
                }
            }
            Section("Feel") {
                LabeledContent {
                    Slider(value: .init(get: { precision ?? 1 - model.config.settings.sensitivity }, set: { precision = $0 }), in: 0...1) {
                        Text("Sensitivity")
                    } minimumValueLabel: { Text("Easy") } maximumValueLabel: { Text("Precise") } onEditingChanged: { editing in
                        guard !editing, let p = precision else { return }
                        model.update { $0.settings.sensitivity = 1 - p }
                        precision = nil
                    }
                    .labelsHidden()
                    .frame(maxWidth: 260)
                } label: {
                    Text("Sensitivity")
                    Text("Easy reacts to small movements; Precise needs deliberate ones.")
                }
                LabeledContent {
                    Slider(value: .init(get: { corner ?? model.config.settings.cornerSize }, set: { corner = $0 }),
                           in: Settings.cornerSizes) {
                        Text("Corner size")
                    } minimumValueLabel: { Text("Small") } maximumValueLabel: { Text("Large") } onEditingChanged: { editing in
                        guard !editing, let c = corner else { return }
                        model.update { $0.settings.cornerSize = c }
                        corner = nil
                    }
                    .labelsHidden()
                    .frame(maxWidth: 260)
                } label: {
                    Text("Corner size")
                    Text("How far into the trackpad a corner tap or corner force click reaches.")
                }
                Toggle(isOn: setting(\.showFeedback)) {
                    Text("Show what ran")
                    Text("A small label near the pointer names the action, then fades.")
                }
            }
            Section("Behavior") {
                Toggle(isOn: setting(\.blockAppResponses)) {
                    Text("Keep apps from reacting to gestures")
                    Text("While a gesture of three or more fingers is on the trackpad, apps don’t also scroll or go back a page.")
                }
                Toggle(isOn: setting(\.ignoreTapsWhileTyping)) {
                    Text("Ignore taps while typing")
                    Text("Taps right after a key press are skipped, so a resting hand doesn’t trigger them.")
                }
                Toggle(isOn: setting(\.alwaysShowDetails)) {
                    Text("Always show details in the gesture editor")
                    Text("Every gesture opens with all its settings, not just the sentence.")
                }
            }
            Section("Updates") {
                Toggle(isOn: setting(\.checkForUpdates)) {
                    Text("Check for updates automatically")
                    Text("Once a day OpenGestures asks GitHub for the latest version. Nothing about you or your Mac is sent.")
                }
                UpdateRow()
            }
            Section {
                LabeledContent {
                    HStack {
                        Button("Reveal") { delegate?.revealConfigFile() }
                        Button("Open") { delegate?.openConfigFile() }
                    }
                } label: {
                    Text("Config file")
                    Text((model.store.url.path as NSString).abbreviatingWithTildeInPath)
                        .lineLimit(1)
                        .truncationMode(.middle)
                }
            } header: {
                Text("Your gestures")
            } footer: {
                Text("All your gestures and settings are saved in this file. To use the same gestures on another Mac, copy it there, or keep it in a synced folder and link to it from here.")
                    .foregroundStyle(.secondary)
            }
        }
        .formStyle(.grouped)
        .disabled(!model.canEdit)
        .navigationTitle("General")
        .task { model.refreshLoginItem() }
        .onReceive(NotificationCenter.default.publisher(for: NSApplication.didBecomeActiveNotification)) { _ in model.refreshLoginItem() }
    }

    private var delegate: AppDelegate? { NSApp.delegate as? AppDelegate }

    /// Shows the real login item state, not just the setting.
    private var launchAtLogin: Binding<Bool> {
        .init(get: { model.loginItem.map { $0.status != .notRegistered } ?? model.config.settings.launchAtLogin },
              set: { model.setLaunchAtLogin($0) })
    }

    private func setting(_ key: WritableKeyPath<Config.Settings, Bool>) -> Binding<Bool> {
        .init(get: { model.config.settings[keyPath: key] }, set: { value in model.update { $0.settings[keyPath: key] = value } })
    }
}

/// The running version, the last check and, when there is one, the new version with Install.
struct UpdateRow: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        let updater = model.updater
        LabeledContent {
            switch updater.state {
            case .checking, .installing: ProgressView().controlSize(.small)
            case let .available(release):
                Button("Install \(release.version.description)…") { (NSApp.delegate as? AppDelegate)?.showUpdate(release) }
            default:
                Button("Check Now") { Task { await updater.check() } }
            }
        } label: {
            Text("OpenGestures \(System.version)")
            switch updater.state {
            case .upToDate: Text("This is the latest version.")
            case let .available(release): Text("Version \(release.version.description) is available.")
            case .installing: Text("Installing…")
            case let .failed(message): Text(message).foregroundStyle(.orange)
            default: EmptyView()
            }
        }
    }
}

/// A new version: its notes as plain text, Install and Relaunch, or Later.
struct UpdateView: View {
    @Environment(AppModel.self) private var model
    let release: Release
    let close: () -> Void

    var body: some View {
        let state = model.updater.state
        VStack(alignment: .leading, spacing: Design.spacing * 1.5) {
            HStack(spacing: Design.spacing * 1.5) {
                Image(nsImage: NSApp.applicationIconImage).resizable().frame(width: 48, height: 48)
                VStack(alignment: .leading, spacing: 2) {
                    Text("OpenGestures \(release.version.description) is available").font(.headline)
                    Text(Updater.canInstall
                         ? "You have \(System.version). Your gestures and settings stay as they are."
                         : "You have \(System.version), signed with your own certificate. Build the new version from source, or download it from the release page.")
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            ScrollView {
                // Plain text on purpose: release notes come from the network.
                Text(release.notes.isEmpty ? "No release notes." : release.notes)
                    .textSelection(.enabled)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(Design.spacing)
            }
            .frame(height: 220)
            .background(.background.secondary, in: RoundedRectangle(cornerRadius: Design.radiusSmall))
            if case let .failed(message) = state { Label(message, systemImage: "exclamationmark.triangle").foregroundStyle(.orange) }
            HStack {
                if Updater.canInstall {
                    Link("Release on GitHub", destination: URL(string: "https://github.com/01wil/OpenGestures/releases/latest")!)
                }
                Spacer()
                Button("Later", action: close).keyboardShortcut(.cancelAction)
                if Updater.canInstall {
                    Button(state == .installing ? "Installing…" : "Install and Relaunch") { Task { await model.updater.install(release) } }
                        .keyboardShortcut(.defaultAction)
                        .buttonStyle(.borderedProminent)
                        .disabled(state == .installing)
                } else {
                    Button("Open Release Page") { NSWorkspace.shared.open(URL(string: "https://github.com/01wil/OpenGestures/releases/latest")!) }
                        .keyboardShortcut(.defaultAction)
                        .buttonStyle(.borderedProminent)
                }
            }
        }
        .padding(Design.spacing * 2.5)
        .frame(width: 520)
    }
}

/// After an update macOS can stop honouring the Accessibility switch. Walks the user through turning it on again
/// and closes itself the moment access works.
struct RegrantView: View {
    @Environment(AppModel.self) private var model
    let close: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: Design.spacing * 2) {
            HStack(spacing: Design.spacing * 1.5) {
                Image(nsImage: NSApp.applicationIconImage).resizable().frame(width: 48, height: 48)
                VStack(alignment: .leading, spacing: 2) {
                    Text("Turn Accessibility on again").font(.headline)
                    Text("After an update, macOS can stop recognizing OpenGestures, even though its switch still looks on. Removing it and adding it again fixes this.")
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            VStack(alignment: .leading, spacing: Design.spacing) {
                Step(n: 1, text: "Click Open Accessibility Settings below.")
                Step(n: 2, text: "Select OpenGestures in the list and click the minus button (−).")
                Step(n: 3, text: "Click the plus button (+), choose OpenGestures in Applications, and switch it on.")
            }
            HStack {
                AccessibilityStatus()
                Spacer()
                Button("Later", action: close)
                Button("Open Accessibility Settings") { NSWorkspace.shared.open(System.accessibilitySettings) }
                    .buttonStyle(.borderedProminent)
            }
        }
        .padding(Design.spacing * 2.5)
        .frame(width: 480)
        .onChange(of: model.accessibilityGranted) { _, granted in if granted { close() } }
    }

    private struct Step: View {
        let n: Int
        let text: String
        var body: some View {
            HStack(alignment: .firstTextBaseline, spacing: Design.spacing) {
                Text("\(n)").font(.callout.monospacedDigit().bold()).frame(width: 18, height: 18)
                    .background(.tint.opacity(0.15), in: Circle()).foregroundStyle(.tint)
                Text(text).fixedSize(horizontal: false, vertical: true)
            }
        }
    }
}

/// Live Accessibility status; polls once a second while on screen as a backup to the change notification.
struct AccessibilityStatus: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        let granted = model.accessibilityGranted
        Group {
            if granted {
                Label("On", systemImage: "checkmark.circle.fill").foregroundStyle(.green)
            } else {
                Label("Off", systemImage: "exclamationmark.circle.fill").foregroundStyle(.orange)
            }
        }
        .labelStyle(.titleAndIcon)
        .fixedSize()
        .animation(Design.stateChange, value: granted)
        .task {
            while !Task.isCancelled {
                model.refreshAccessibility()
                try? await Task.sleep(for: .seconds(1))
            }
        }
    }
}

struct PermissionsPane: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        let granted = model.accessibilityGranted
        Form {
            Section {
                HStack(alignment: .top, spacing: Design.spacing * 1.5) {
                    Image(systemName: "accessibility")
                        .font(.title)
                        .foregroundStyle(.tint)
                        .frame(width: 32)
                    VStack(alignment: .leading, spacing: Design.spacing / 2) {
                        Text("Accessibility").font(.headline)
                        Text("Lets OpenGestures arrange and switch windows, and press the keys and clicks your gestures ask for.")
                            .foregroundStyle(.secondary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    Spacer(minLength: Design.spacing)
                    AccessibilityStatus()
                }
                .padding(.vertical, Design.spacing / 2)
                if !granted {
                    HStack {
                        Spacer()
                        Button("Open Accessibility Settings…", action: System.requestAccessibility)
                            .buttonStyle(.borderedProminent)
                    }
                }
            } footer: {
                HStack(alignment: .firstTextBaseline, spacing: Design.spacing / 2) {
                    Text("Switch is on, but gestures do nothing?").foregroundStyle(.secondary)
                    Button("Show How to Fix It") { (NSApp.delegate as? AppDelegate)?.showRegrant() }
                        .buttonStyle(.link)
                    Spacer()
                }
                .font(.callout)
            }
        }
        .formStyle(.grouped)
        .navigationTitle("Permissions")
    }
}

struct AboutPane: View {
    var body: some View {
        VStack(spacing: Design.spacing) {
            Image(nsImage: NSApp.applicationIconImage)
                .resizable()
                .frame(width: Design.aboutIcon, height: Design.aboutIcon)
            Text("OpenGestures").font(.title2).bold()
            Text("Version \(System.version) · Free software under GPL-3.0-or-later").foregroundStyle(.secondary)
            Link("github.com/01wil/OpenGestures", destination: System.repository)
            Button("Show Welcome…") { (NSApp.delegate as? AppDelegate)?.showOnboarding() }
                .padding(.top)
        }
        .padding()
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .navigationTitle("About")
    }
}
