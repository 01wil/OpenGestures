// SPDX-License-Identifier: GPL-3.0-or-later

import AppCore
import CoreGraphics
import Model
import SwiftUI

/// The one picker each gesture kind needs besides finger count.
struct GestureParameter: View {
    @SwiftUI.Binding var draft: GestureDraft

    var body: some View {
        switch draft.kind {
        case .swipe, .forceSwipe:
            choice("Direction", $draft.direction, Gesture.Direction.allCases) { $0.rawValue.capitalized }
        case .pinch:
            choice("Direction", $draft.pinch, Gesture.PinchDirection.allCases) { $0 == .pinchIn ? "In" : "Out" }
        case .rotate:
            choice("Direction", $draft.rotation, Gesture.Rotation.allCases) { $0 == .clockwise ? "Clockwise" : "Counterclockwise" }
        case .tipTap:
            choice("Tap side", $draft.side, Gesture.Side.allCases) { $0.rawValue.capitalized }
        case .edgeSwipe, .edgeSlide:
            choice("Edge", $draft.edge, Gesture.Edge.allCases) { $0.rawValue.capitalized }
        case .cornerTap, .cornerForceClick:
            choice("Corner", $draft.corner, Gesture.Corner.allCases) { $0.title.capitalized }
        case .tap, .forceClick, .doubleTap, .hold, .click:
            EmptyView()
        }
    }

    private func choice<T: Hashable>(_ title: String, _ selection: SwiftUI.Binding<T>, _ values: [T], _ name: @escaping (T) -> String) -> some View {
        Picker(title, selection: selection) {
            ForEach(values, id: \.self) { Text(name($0)) }
        }
        .pickerStyle(.segmented)
    }
}

/// Only the fields the chosen action needs.
struct ActionFields: View {
    @SwiftUI.Binding var action: Action

    var body: some View {
        switch action {
        case let .windowLayout(layout):
            Picker("Layout", selection: .init(get: { layout }, set: { action = .windowLayout($0) })) {
                ForEach(WindowLayout.allCases, id: \.self) { Text($0.title) }
            }
        case let .keyboardShortcut(combo):
            LabeledContent("Shortcut") { ShortcutRecorder(combo: combo) { action = .keyboardShortcut($0) } }
        case let .openApp(id):
            LabeledContent("App") {
                HStack {
                    if !id.isEmpty { AppLabel(bundleID: id) }
                    Button("Choose…") { if let picked = System.chooseApps(multiple: false).first { action = .openApp(bundleID: picked) } }
                }
            }
        case let .openURL(url):
            TextField("URL", text: .init(get: { url }, set: { action = .openURL($0) }), prompt: Text("https://"))
        case let .openFile(path):
            LabeledContent("File") {
                HStack {
                    Text(path.isEmpty ? "None" : (path as NSString).lastPathComponent).foregroundStyle(.secondary)
                    Button("Choose…") { if let picked = System.chooseFile() { action = .openFile(path: picked) } }
                }
            }
        case let .shellScript(script):
            ScriptField(title: "Script", text: .init(get: { script }, set: { action = .shellScript($0) }))
        case let .appleScript(script):
            ScriptField(title: "Script", text: .init(get: { script }, set: { action = .appleScript($0) }))
        case let .shortcut(name):
            TextField("Shortcut name", text: .init(get: { name }, set: { action = .shortcut(name: $0) }), prompt: Text("As named in Shortcuts"))
        case let .window(command):
            Picker("Command", selection: .init(get: { command }, set: { action = .window($0) })) {
                ForEach(WindowCommand.allCases, id: \.self) { Text($0.title) }
            }
        case let .systemKey(key):
            Picker("Key", selection: .init(get: { key }, set: { action = .systemKey($0) })) {
                ForEach(SystemKey.allCases, id: \.self) { Text($0.title) }
            }
        case let .adjust(target):
            Picker("Adjusts", selection: .init(get: { target }, set: { action = .adjust($0) })) {
                ForEach(AdjustTarget.allCases, id: \.self) { Text($0.rawValue.capitalized) }
            }
        case let .mouseClick(button):
            Picker("Button", selection: .init(get: { button }, set: { action = .mouseClick($0) })) {
                ForEach(MouseButton.allCases, id: \.self) { Text($0.rawValue.capitalized) }
            }
            .pickerStyle(.segmented)
        case .previousWindow, .nextWindow, .previousDisplay, .nextDisplay, .cursorToNextDisplay:
            EmptyView()
        }
    }
}

/// Why Save is unavailable, next to the field that needs filling.
struct Hint: View {
    let text: String
    init(_ text: String) { self.text = text }

    var body: some View {
        Label(text, systemImage: "info.circle").foregroundStyle(.secondary)
    }
}

struct ScriptField: View {
    let title: String
    @SwiftUI.Binding var text: String

    var body: some View {
        TextEditor(text: $text)
            .font(.body.monospaced())
            .frame(height: Design.scriptHeight)
            .accessibilityLabel(title)
    }
}

/// Click, then press the shortcut. Escape cancels.
struct ShortcutRecorder: View {
    let combo: KeyCombo
    let onChange: (KeyCombo) -> Void
    @ViewState private var monitor: Any?

    var body: some View {
        Button(monitor != nil ? "Type shortcut…" : combo.key.isEmpty ? "Record Shortcut" : combo.display, action: toggle)
            .onDisappear(perform: stop)
    }

    private func toggle() {
        if monitor != nil { return stop() }
        monitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { event in
            let held = Modifiers(CGEventFlags(rawValue: UInt64(event.modifierFlags.rawValue)))
            if event.keyCode != 53 || !held.isEmpty,
               let combo = KeyCombo(keyCode: event.keyCode, characters: event.charactersIgnoringModifiers ?? "", modifiers: held) {
                onChange(combo)
            }
            stop()
            return nil
        }
    }

    private func stop() {
        if let monitor { NSEvent.removeMonitor(monitor) }
        monitor = nil
    }
}
