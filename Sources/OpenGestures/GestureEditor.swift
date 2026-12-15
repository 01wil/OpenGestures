// SPDX-License-Identifier: GPL-3.0-or-later

import Actions
import AppCore
import Config
import Model
import SwiftUI

/// Edits one gesture as a sentence ("When I swipe left with 4 fingers anywhere in all apps, previous window.") over
/// a large drawing of it. Every part of the sentence is a menu. Show Details adds the full form below.
struct GestureEditor: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    private let original: GestureBinding
    private let isNew: Bool

    /// One step, or two for a chain ("and then").
    @ViewState private var steps: [GestureDraft]
    @ViewState private var modifiers: Modifiers
    @ViewState private var apps: [String]
    @ViewState private var place: Place
    @ViewState private var action: Action
    @ViewState private var name: String
    @ViewState private var keepPointerStill: Bool
    @ViewState private var haptic: HapticFeedback?
    @ViewState private var showDetails: Bool
    @ViewState private var recording = false
    @ViewState private var live: [Touch]?
    @ViewState private var problem: String?
    @ViewState private var confirmDelete = false

    init(binding: GestureBinding, isNew: Bool) {
        original = binding
        self.isNew = isNew
        _steps = State(initialValue: (binding.after.map { [GestureDraft($0)] } ?? []) + [GestureDraft(binding.gesture)])
        _modifiers = State(initialValue: binding.modifiers)
        _apps = State(initialValue: binding.apps)
        _place = State(initialValue: binding.place)
        _action = State(initialValue: binding.action)
        _name = State(initialValue: binding.name ?? "")
        _keepPointerStill = State(initialValue: binding.keepPointerStill)
        _haptic = State(initialValue: binding.haptic)
        _showDetails = State(initialValue: false)
    }

    /// A second step always has the first step's fingers, and only follows a step that can be continued.
    private var fields: BindingFields {
        var last = steps[steps.count - 1]
        let chained = steps.count > 1 && steps[0].gesture.canContinue
        if chained { last.fingers = steps[0].gesture.fingers }
        return BindingFields(gesture: chained || steps.count == 1 ? last.gesture : steps[0].gesture, after: chained ? steps[0].gesture : nil,
                      modifiers: modifiers, apps: apps, place: place, action: action, name: name, keepPointerStill: keepPointerStill,
                      haptic: haptic)
    }

    private var result: GestureBinding { fields.applied(to: original) }

    var body: some View {
        let others = model.config.bindings.filter { $0.id != original.id }
        VStack(spacing: 0) {
            ScrollView {
                VStack(alignment: .leading, spacing: Design.spacing * 2) {
                    stage
                    sentence
                    contextual
                    if let problem { Label(problem, systemImage: "xmark.octagon").foregroundStyle(.red) }
                    NoteList(notes: Notes(others + [result], only: result.id))
                    if showDetails { Details(steps: $steps, modifiers: $modifiers, apps: $apps, place: $place, name: $name, haptic: $haptic) }
                }
                .padding(Design.spacing * 2.5)
            }
            Divider()
            footer
        }
        .frame(width: Design.sheetWidth)
        .frame(minHeight: 420, idealHeight: showDetails ? 720 : hasContext ? 540 : 440)
        .onAppear { showDetails = model.config.settings.alwaysShowDetails }
        .onDisappear {
            if recording { model.engine.cancelRecording() }
            model.engine.observeTouches(nil)
        }
    }

    // MARK: Stage

    private var stage: some View {
        let current = fields
        return VStack(spacing: Design.spacing) {
            ZStack(alignment: .bottomTrailing) {
                ZStack {
                    if recording {
                        GestureDrawing(gesture: current.gesture, live: live ?? [], style: .stage).transition(.opacity)
                    } else {
                        GestureDrawing(gesture: current.gesture, after: current.after, style: .stage).transition(.opacity)
                    }
                }
                .frame(maxWidth: .infinity)
            }
            HStack {
                Text(recording ? "Perform the gesture on your trackpad…" : result.gestureDescription)
                    .foregroundStyle(.secondary)
                    .contentTransition(.opacity)
                Spacer()
                Button(recording ? "Cancel" : "Perform It Instead", action: toggleRecording)
                    .help("Do the gesture on the trackpad and the sentence follows.")
            }
            .font(.callout)
        }
    }

    private func toggleRecording() {
        if recording {
            model.engine.cancelRecording()
            model.engine.observeTouches(nil)
            recording = false
            return
        }
        recording = true
        live = []
        model.engine.observeTouches { live = $0 }
        model.engine.record { result in
            withAnimation(.easeInOut(duration: 0.4)) {
                steps = (result.after.map { [GestureDraft($0)] } ?? []) + [GestureDraft(result.gesture)]
                modifiers = result.modifiers
                recording = false
            }
            model.engine.observeTouches(nil)
        }
    }

    // MARK: Sentence

    private var sentence: some View {
        FlowLayout(spacing: 5, lineSpacing: 8) {
            Word("When I")
            ForEach(steps.indices, id: \.self) { i in
                if i > 0 { Word("then") }
                StepTokens(draft: $steps[i], chained: i > 0, firstFingers: steps[0].gesture.fingers)
                if i > 0 {
                    Button("Remove step", systemImage: "xmark.circle.fill") { withAnimation(.smooth) { _ = steps.popLast() } }
                        .labelStyle(.iconOnly)
                        .buttonStyle(.borderless)
                        .foregroundStyle(.tertiary)
                }
            }
            Token(place.phrase) {
                ForEach(Place.allCases, id: \.self) { p in
                    Toggle(p.phrase, isOn: .init(get: { place == p }, set: { if $0 { place = p } }))
                }
            }
            if !modifiers.isEmpty {
                Word("holding")
                Token(modifiers.symbols.joined()) { ModifierMenu(modifiers: $modifiers) }
            }
            Word("in")
            // Punctuation sits flush against the token before it, and wraps with it.
            HStack(spacing: 1) {
                Token(appsPhrase) { AppsMenu(apps: $apps) }
                Word(",")
            }
            HStack(spacing: 1) {
                Token(action.summary(appName: System.appName).lowercasedFirst, prominent: true) {
                    ForEach(ActionMenu.sections, id: \.title) { section in
                        Section(section.title) {
                            ForEach(section.items, id: \.title) { item in
                                Toggle(item.title, isOn: .init(get: { ActionMenu.matches(action, item.action) },
                                                               set: { if $0 && !ActionMenu.matches(action, item.action) { action = item.action } }))
                            }
                        }
                    }
                }
                Word(".")
            }
            if steps.count == 1, steps[0].gesture.canContinue {
                Button("And Then…", systemImage: "plus") {
                    withAnimation(.smooth) {
                        var next = GestureDraft(.swipe(fingers: steps[0].gesture.fingers, direction: .up))
                        if case .swipe(_, .up) = steps[0].gesture { next.direction = .right }
                        steps.append(next)
                    }
                }
                .buttonStyle(.borderless)
                .help("Keep your fingers on the trackpad and do a second motion. The second step gets its own action.")
            }
        }
        .font(.title3)
    }


    private var appsPhrase: String {
        switch apps.count {
        case 0: "all apps"
        case 1: System.appName(apps[0]) ?? apps[0]
        default: "\(apps.count) apps"
        }
    }

    private var needsInput: Bool {
        switch action {
        case .keyboardShortcut, .openApp, .openURL, .openFile, .shortcut, .shellScript, .appleScript, .playback: true
        case let .systemKey(key): Playback.supports(key)
        default: false
        }
    }

    private var hasContext: Bool { needsInput || fields.gesture.isContinuous }

    /// The input the chosen action needs, right under the sentence.
    @ViewBuilder private var contextual: some View {
        if hasContext {
            Form {
                if needsInput {
                    ActionFields(action: $action)
                    if let hint = action.missingField { Hint(hint) }
                }
                if fields.gesture.isContinuous {
                    Toggle(isOn: $keepPointerStill) {
                        Text("Keep the pointer still")
                        Text("The pointer stays where it was while your finger slides.")
                    }
                }
            }
            .formStyle(.grouped)
            .scrollDisabled(true)
            .frame(maxHeight: 200)
            .padding(.horizontal, -Design.spacing * 2)
        }
    }

    // MARK: Footer

    private var footer: some View {
        HStack {
            if !isNew {
                Button("Delete…", role: .destructive) { confirmDelete = true }
                    .confirmationDialog("Delete “\(original.title)”?", isPresented: $confirmDelete) {
                        Button("Delete", role: .destructive) {
                            if model.update({ $0.remove(id: original.id) }) { dismiss() } else { problem = notSaved }
                        }
                    } message: {
                        Text("You can’t undo this. To keep it for later, switch it off instead.")
                    }
            }
            Toggle("Show Details", isOn: $showDetails.animation(.smooth))
                .toggleStyle(.checkbox)
            Spacer()
            Button("Cancel", role: .cancel) { dismiss() }
                .keyboardShortcut(.cancelAction)
            Button("Done", action: save)
                .keyboardShortcut(.defaultAction)
                .buttonStyle(.borderedProminent)
                .disabled(action.missingField != nil)
        }
        .padding()
    }

    private var notSaved: String {
        model.canEdit ? "Couldn’t save the config file." : "The config file has an error. Fix or delete it first."
    }

    private func save() {
        var gone = false
        if !model.update({ gone = !$0.save(fields, to: original, isNew: isNew) }) {
            problem = notSaved
        } else if gone {
            problem = "This gesture was removed from the config file meanwhile. Cancel to close."
        } else {
            dismiss()
        }
    }
}

// MARK: Sentence parts

private struct Word: View {
    let text: String
    init(_ text: String) { self.text = text }
    var body: some View { Text(text).foregroundStyle(.secondary) }
}

/// A part of the sentence that opens a menu.
private struct Token<Content: View>: View {
    let title: String
    var prominent = false
    @ViewBuilder let content: () -> Content

    init(_ title: String, prominent: Bool = false, @ViewBuilder content: @escaping () -> Content) {
        self.title = title
        self.prominent = prominent
        self.content = content
    }

    var body: some View {
        Menu {
            content()
        } label: {
            HStack(spacing: 3) {
                Text(title)
                Image(systemName: "chevron.down").font(.caption2.weight(.semibold)).foregroundStyle(.tertiary)
            }
            .padding(Design.tokenPadding)
            .background(prominent ? AnyShapeStyle(.tint.opacity(0.14)) : AnyShapeStyle(.quaternary),
                        in: RoundedRectangle(cornerRadius: Design.radiusSmall, style: .continuous))
            .foregroundStyle(prominent ? AnyShapeStyle(.tint) : AnyShapeStyle(.primary))
        }
        .menuStyle(.button)
        .buttonStyle(.plain)
        .menuIndicator(.hidden)
        .fixedSize()
        .accessibilityLabel(title)
    }
}

/// Motion, its detail and the fingers, as tokens.
private struct StepTokens: View {
    @SwiftUI.Binding var draft: GestureDraft
    /// A second step keeps the first step's fingers and can only swipe or pinch.
    let chained: Bool
    let firstFingers: Int

    var body: some View {
        Token(draft.kind.verb) {
            ForEach(kinds, id: \.self) { kind in
                Toggle(isOn: .init(get: { draft.kind == kind }, set: { if $0 { draft.kind = kind } })) {
                    Label(kind.title, systemImage: GestureDraft.example(kind).symbolName)
                }
            }
        }
        detail
        if let range = draft.kind.fingers, !chained {
            Word("with")
            Token(draft.fingers == 1 ? "1 finger" : "\(draft.fingers) fingers") {
                ForEach(Array(range), id: \.self) { n in
                    Toggle(n == 1 ? "1 finger" : "\(n) fingers", isOn: .init(get: { draft.fingers == n }, set: { if $0 { draft.fingers = n } }))
                }
            }
        }
    }

    private var kinds: [GestureKind] {
        chained ? [.swipe, .pinch] : GestureKind.allCases
    }

    @ViewBuilder private var detail: some View {
        switch draft.kind {
        case .swipe, .forceSwipe:
            Token(draft.direction.rawValue) { choices(TrackpadGesture.Direction.allCases, $draft.direction) { $0.rawValue.capitalized } }
        case .pinch:
            Token(draft.pinch == .pinchIn ? "in" : "out") { choices(TrackpadGesture.PinchDirection.allCases, $draft.pinch) { $0 == .pinchIn ? "In" : "Out" } }
        case .rotate:
            Token(draft.rotation == .clockwise ? "clockwise" : "counterclockwise") {
                choices(TrackpadGesture.Rotation.allCases, $draft.rotation) { $0 == .clockwise ? "Clockwise" : "Counterclockwise" }
            }
        case .tipTap:
            let place: (TrackpadGesture.Side) -> String = { $0 == .middle ? "between" : "to the \($0.rawValue) of" }
            Token(place(draft.gesture.tipTapSide ?? draft.side)) {
                choices(GestureDraft.tipTapSides(resting: draft.resting), $draft.side) { place($0).capitalizedFirst }
            }
            Token(draft.resting == 1 ? "1 resting finger" : "\(draft.resting) resting fingers") {
                choices(Array(TrackpadGesture.tipTapResting), $draft.resting) { $0 == 1 ? "1 resting finger" : "\($0) resting fingers" }
            }
        case .edgeSwipe, .edgeSlide:
            Word(draft.kind == .edgeSwipe ? "in from the" : "along the")
            Token("\(draft.edge.rawValue) edge") { choices(TrackpadGesture.Edge.allCases, $draft.edge) { $0.rawValue.capitalized } }
        case .cornerTap, .cornerForceClick:
            Word("in the")
            Token("\(draft.corner.title) corner") { choices(TrackpadGesture.Corner.allCases, $draft.corner) { $0.title.capitalized } }
        case .tap, .doubleTap, .hold, .click, .forceClick:
            EmptyView()
        }
    }

    private func choices<T: Hashable>(_ values: [T], _ selection: SwiftUI.Binding<T>, _ name: @escaping (T) -> String) -> some View {
        ForEach(values, id: \.self) { v in
            Toggle(name(v), isOn: .init(get: { selection.wrappedValue == v }, set: { if $0 { selection.wrappedValue = v } }))
        }
    }
}

private struct ModifierMenu: View {
    @SwiftUI.Binding var modifiers: Modifiers

    var body: some View {
        ForEach(Modifiers.ordered, id: \.1) { modifier, symbol in
            Toggle("\(symbol) \(Self.name(modifier))", isOn: .init(
                get: { modifiers.contains(modifier) },
                set: { if $0 { modifiers.insert(modifier) } else { modifiers.remove(modifier) } }))
        }
    }

    static func name(_ m: Modifiers) -> String {
        switch m {
        case .control: "Control"
        case .option: "Option"
        case .shift: "Shift"
        default: "Command"
        }
    }
}

private struct AppsMenu: View {
    @SwiftUI.Binding var apps: [String]

    var body: some View {
        Toggle("All apps", isOn: .init(get: { apps.isEmpty }, set: { if $0 { apps = [] } }))
        Section("Only in") {
            ForEach(System.runningApps, id: \.id) { app in
                Toggle(app.name, isOn: .init(get: { apps.contains(app.id) },
                                             set: { if $0 { apps.append(app.id) } else { apps.removeAll { $0 == app.id } } }))
            }
            Button("Choose from Applications…") { apps += System.chooseApps(multiple: true).filter { !apps.contains($0) } }
        }
    }
}

// MARK: Details

/// The full form, for people who want every field at once.
private struct Details: View {
    @SwiftUI.Binding var steps: [GestureDraft]
    @SwiftUI.Binding var modifiers: Modifiers
    @SwiftUI.Binding var apps: [String]
    @SwiftUI.Binding var place: Place
    @SwiftUI.Binding var name: String
    @SwiftUI.Binding var haptic: HapticFeedback?

    var body: some View {
        Form {
            Section {
                TextField("Name", text: $name, prompt: Text("Shown instead of the action"))
            }
            ForEach(steps.indices, id: \.self) { i in
                Section(steps.count > 1 ? (i == 0 ? "First step" : "Then") : "Gesture") {
                    Picker("Motion", selection: $steps[i].kind) {
                        ForEach(i == 0 ? GestureKind.allCases : [.swipe, .pinch], id: \.self) { Text($0.title) }
                    }
                    if let range = steps[i].kind.fingers, i == 0 {
                        Picker("Fingers", selection: $steps[i].fingers) {
                            ForEach(Array(range), id: \.self) { Text("\($0)") }
                        }
                        .pickerStyle(.segmented)
                    }
                    GestureParameter(draft: $steps[i])
                }
            }
            Section {
                Picker("Where", selection: $place) {
                    ForEach(Place.allCases, id: \.self) { Text($0.phrase.capitalizedFirst) }
                }
                LabeledContent("Hold keys") {
                    HStack(spacing: Design.spacing) {
                        ForEach(Modifiers.ordered, id: \.1) { modifier, symbol in
                            Toggle(symbol, isOn: .init(
                                get: { modifiers.contains(modifier) },
                                set: { if $0 { modifiers.insert(modifier) } else { modifiers.remove(modifier) } }))
                            .toggleStyle(.button)
                            .help(ModifierMenu.name(modifier))
                        }
                    }
                }
            } footer: {
                Text("A gesture limited to a place or to apps wins over the same gesture without a limit.")
                    .foregroundStyle(.secondary)
            }
            Section("Apps") {
                if apps.isEmpty { Text("All apps").foregroundStyle(.secondary) }
                ForEach(apps, id: \.self) { id in
                    HStack {
                        AppLabel(bundleID: id)
                        Spacer()
                        Button("Remove", systemImage: "minus.circle") { apps.removeAll { $0 == id } }
                            .labelStyle(.iconOnly)
                            .buttonStyle(.borderless)
                    }
                }
                Menu("Add App") { AppsMenu(apps: $apps) }
            }
            Section {
                Picker("Feedback type", selection: $haptic) {
                    Text("None").tag(HapticFeedback?.none)
                    ForEach(HapticFeedback.allCases, id: \.self) { feedback in
                        Text(feedback.title).tag(Optional(feedback))
                    }
                }
            } header: {
                Text("Haptic feedback")
            } footer: {
                Text("Choose the trackpad feedback played when this gesture runs. Different actions can use different feedback types.")
                    .foregroundStyle(.secondary)
            }
        }
        .formStyle(.grouped)
        .scrollDisabled(true)
        .frame(minHeight: 520)
        .padding(.horizontal, -Design.spacing * 2)
    }
}

/// Clashes and other notes for this gesture, quiet and below the sentence.
struct NoteList: View {
    let notes: Notes

    var body: some View {
        if !notes.messages.isEmpty {
            VStack(alignment: .leading, spacing: Design.spacing) {
                ForEach(notes.messages, id: \.self) { Label($0, systemImage: "exclamationmark.triangle").foregroundStyle(.secondary) }
                if notes.hasConflict {
                    Button("Open Trackpad Settings…") { NSWorkspace.shared.open(System.trackpadSettings) }
                }
            }
            .font(.callout)
        }
    }
}

extension GestureKind {
    /// The token's word in the sentence.
    var verb: String {
        switch self {
        case .swipe: "swipe"
        case .tap: "tap"
        case .doubleTap: "double-tap"
        case .hold: "rest fingers still"
        case .click: "click"
        case .forceClick: "force click"
        case .forceSwipe: "force click and swipe"
        case .pinch: "pinch"
        case .rotate: "rotate"
        case .tipTap: "TipTap"
        case .edgeSwipe: "swipe"
        case .edgeSlide: "slide"
        case .cornerTap: "tap"
        case .cornerForceClick: "force click"
        }
    }
}

extension GestureDraft {
    /// A representative gesture of a kind, for its menu symbol.
    static func example(_ kind: GestureKind) -> TrackpadGesture {
        var d = GestureDraft(.tap(fingers: 3))
        d.kind = kind
        return d.gesture
    }
}

extension String {
    var lowercasedFirst: String { prefix(1).lowercased() + dropFirst() }
    var capitalizedFirst: String { prefix(1).uppercased() + dropFirst() }
}
