// SPDX-License-Identifier: GPL-3.0-or-later

import AppCore
import AppKit
import Config
import Localization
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
                    Text(L10n.t("Gestures on"))
                    Text(L10n.t("Pause every gesture at once. The menu bar icon has the same switch."))
                }
                Toggle(L10n.t("Launch at login"), isOn: launchAtLogin)
                if let login = model.loginItem {
                    if let error = login.error {
                        Text(L10n.t("Couldn’t change launch at login: %@", error)).foregroundStyle(.red)
                    }
                    if login.status == .requiresApproval {
                        LabeledContent {
                            Button(L10n.t("Open Login Items…")) { SMAppService.openSystemSettingsLoginItems() }
                        } label: {
                            Text(L10n.t("Requires approval in System Settings › General › Login Items.")).foregroundStyle(.orange)
                        }
                    }
                }
                Toggle(isOn: setting(\.showMenuBarIcon)) {
                    Text(L10n.t("Show menu bar icon"))
                    Text(L10n.t("When hidden, open OpenGestures again to get here."))
                }
            }
            Section(L10n.t("Feel")) {
                LabeledContent {
                    Slider(value: .init(get: { precision ?? 1 - model.config.settings.sensitivity }, set: { precision = $0 }), in: 0...1) {
                        Text(L10n.t("Sensitivity"))
                    } minimumValueLabel: { Text(L10n.t("Easy")) } maximumValueLabel: { Text(L10n.t("Precise")) } onEditingChanged: { editing in
                        guard !editing, let p = precision else { return }
                        model.update { $0.settings.sensitivity = 1 - p }
                        precision = nil
                    }
                    .labelsHidden()
                    .frame(maxWidth: 260)
                } label: {
                    Text(L10n.t("Sensitivity"))
                    Text(L10n.t("Easy reacts to small movements; Precise needs deliberate ones."))
                }
                LabeledContent {
                    Slider(value: .init(get: { corner ?? model.config.settings.cornerSize }, set: { corner = $0 }),
                           in: Settings.cornerSizes) {
                        Text(L10n.t("Corner size"))
                    } minimumValueLabel: { Text(L10n.t("Small")) } maximumValueLabel: { Text(L10n.t("Large")) } onEditingChanged: { editing in
                        guard !editing, let c = corner else { return }
                        model.update { $0.settings.cornerSize = c }
                        corner = nil
                    }
                    .labelsHidden()
                    .frame(maxWidth: 260)
                } label: {
                    Text(L10n.t("Corner size"))
                    Text(L10n.t("How far into the trackpad a corner tap or corner force click reaches."))
                }
                Toggle(isOn: setting(\.showFeedback)) {
                    Text(L10n.t("Show what ran"))
                    Text(L10n.t("A small label near the pointer names the action, then fades."))
                }
            }
            Section(L10n.t("Behavior")) {
                Toggle(isOn: setting(\.blockAppResponses)) {
                    Text(L10n.t("Keep apps from reacting to gestures"))
                    Text(L10n.t("While a gesture of three or more fingers is on the trackpad, apps don’t also scroll or go back a page."))
                }
                Toggle(isOn: setting(\.ignoreTapsWhileTyping)) {
                    Text(L10n.t("Ignore taps while typing"))
                    Text(L10n.t("Taps right after a key press are skipped, so a resting hand doesn’t trigger them."))
                }
                Toggle(isOn: setting(\.alwaysShowDetails)) {
                    Text(L10n.t("Always show details in the gesture editor"))
                    Text(L10n.t("Every gesture opens with all its settings, not just the sentence."))
                }
            }
            Section(L10n.t("Updates")) {
                Toggle(isOn: setting(\.checkForUpdates)) {
                    Text(L10n.t("Check for updates automatically"))
                    Text(L10n.t("Once a day OpenGestures asks GitHub for the latest version. Nothing about you or your Mac is sent."))
                }
                UpdateRow()
            }
            Section(L10n.t("Language")) {
                Picker(selection: language) {
                    ForEach(AppLanguage.allCases, id: \.self) { language in
                        Text(language.title).tag(language)
                    }
                } label: {
                    Text(L10n.t("Language"))
                    Text(L10n.t("Follows the Mac’s language by default."))
                }
            }
            Section {
                LabeledContent {
                    HStack {
                        Button(L10n.t("Reveal")) { delegate?.revealConfigFile() }
                        Button(L10n.t("Open")) { delegate?.openConfigFile() }
                    }
                } label: {
                    Text(L10n.t("Config file"))
                    Text((model.store.url.path as NSString).abbreviatingWithTildeInPath)
                        .lineLimit(1)
                        .truncationMode(.middle)
                }
            } header: {
                Text(L10n.t("Your gestures"))
            } footer: {
                Text(L10n.t("All your gestures and settings are saved in this file. To use the same gestures on another Mac, copy it there, or keep it in a synced folder and link to it from here."))
                    .foregroundStyle(.secondary)
            }
        }
        .formStyle(.grouped)
        .disabled(!model.canEdit)
        .navigationTitle(L10n.t("General"))
        .task { model.refreshLoginItem() }
        .onReceive(NotificationCenter.default.publisher(for: NSApplication.didBecomeActiveNotification)) { _ in model.refreshLoginItem() }
        .onChange(of: model.config.settings.language) { _, _ in (NSApp.delegate as? AppDelegate)?.refreshMainMenu() }
    }

    private var delegate: AppDelegate? { NSApp.delegate as? AppDelegate }

    private var language: Binding<AppLanguage> {
        .init(get: { model.config.settings.language }, set: { value in model.update { $0.settings.language = value } })
    }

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
                Button(L10n.t("Install %@…", release.version.description)) { (NSApp.delegate as? AppDelegate)?.showUpdate(release) }
            default:
                Button(L10n.t("Check Now")) { Task { await updater.check() } }
            }
        } label: {
            Text(L10n.t("OpenGestures %@", System.version))
            switch updater.state {
            case .upToDate: Text(L10n.t("This is the latest version."))
            case let .available(release): Text(L10n.t("Version %@ is available.", release.version.description))
            case .installing: Text(L10n.t("Installing…"))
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
                    Text(L10n.t("OpenGestures %@ is available", release.version.description)).font(.headline)
                    Text(Updater.canInstall
                         ? L10n.t("You have %@. Your gestures and settings stay as they are.", System.version)
                         : L10n.t("You have %@, signed with your own certificate. Build the new version from source, or download it from the release page.", System.version))
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            ScrollView {
                // Plain text on purpose: release notes come from the network.
                Text(release.notes.isEmpty ? L10n.t("No release notes.") : release.notes)
                    .textSelection(.enabled)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(Design.spacing)
            }
            .frame(height: 220)
            .background(.background.secondary, in: RoundedRectangle(cornerRadius: Design.radiusSmall))
            if case let .failed(message) = state { Label(message, systemImage: "exclamationmark.triangle").foregroundStyle(.orange) }
            HStack {
                if Updater.canInstall {
                    Link(L10n.t("Release on GitHub"), destination: URL(string: "https://github.com/01wil/OpenGestures/releases/latest")!)
                }
                Spacer()
                Button(L10n.t("Later"), action: close).keyboardShortcut(.cancelAction)
                if Updater.canInstall {
                    Button(state == .installing ? L10n.t("Installing…") : L10n.t("Install and Relaunch")) { Task { await model.updater.install(release) } }
                        .keyboardShortcut(.defaultAction)
                        .buttonStyle(.borderedProminent)
                        .disabled(state == .installing)
                } else {
                    Button(L10n.t("Open Release Page")) { NSWorkspace.shared.open(URL(string: "https://github.com/01wil/OpenGestures/releases/latest")!) }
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
                    Text(L10n.t("Turn Accessibility on again")).font(.headline)
                    Text(L10n.t("After an update, macOS can stop recognizing OpenGestures, even though its switch still looks on. Removing it and adding it again fixes this."))
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            VStack(alignment: .leading, spacing: Design.spacing) {
                Step(n: 1, text: L10n.t("Click Open Accessibility Settings below."))
                Step(n: 2, text: L10n.t("Select OpenGestures in the list and click the minus button (−)."))
                Step(n: 3, text: L10n.t("Click the plus button (+), choose OpenGestures in Applications, and switch it on."))
            }
            HStack {
                AccessibilityStatus()
                Spacer()
                Button(L10n.t("Later"), action: close)
                Button(L10n.t("Open Accessibility Settings")) { NSWorkspace.shared.open(System.accessibilitySettings) }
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
                Label(L10n.t("On"), systemImage: "checkmark.circle.fill").foregroundStyle(.green)
            } else {
                Label(L10n.t("Off"), systemImage: "exclamationmark.circle.fill").foregroundStyle(.orange)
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
                        Text(L10n.t("Accessibility")).font(.headline)
                        Text(L10n.t("Lets OpenGestures arrange and switch windows, and press the keys and clicks your gestures ask for."))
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
                        Button(L10n.t("Open Accessibility Settings…"), action: System.requestAccessibility)
                            .buttonStyle(.borderedProminent)
                    }
                }
            } footer: {
                HStack(alignment: .firstTextBaseline, spacing: Design.spacing / 2) {
                    Text(L10n.t("Switch is on, but gestures do nothing?")).foregroundStyle(.secondary)
                    Button(L10n.t("Show How to Fix It")) { (NSApp.delegate as? AppDelegate)?.showRegrant() }
                        .buttonStyle(.link)
                    Spacer()
                }
                .font(.callout)
            }
        }
        .formStyle(.grouped)
        .navigationTitle(L10n.t("Permissions"))
    }
}

struct AboutPane: View {
    var body: some View {
        VStack(spacing: Design.spacing) {
            Image(nsImage: NSApp.applicationIconImage)
                .resizable()
                .frame(width: Design.aboutIcon, height: Design.aboutIcon)
            Text("OpenGestures").font(.title2).bold()
            Text(L10n.t("Version %@ · Free software under GPL-3.0-or-later", System.version)).foregroundStyle(.secondary)
            Link("github.com/01wil/OpenGestures", destination: System.repository)
            Button(L10n.t("Show Welcome…")) { (NSApp.delegate as? AppDelegate)?.showOnboarding() }
                .padding(.top)
        }
        .padding()
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .navigationTitle(L10n.t("About"))
    }
}
