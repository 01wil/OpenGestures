// SPDX-License-Identifier: GPL-3.0-or-later

import Actions
import AppCore
import Config
import Localization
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
        _showDetails = State(initialValue: false)
    }

    /// A second step always has the first step's fingers, and only follows a step that can be continued.
    private var fields: BindingFields {
        var last = steps[steps.count - 1]
        let chained = steps.count > 1 && steps[0].gesture.canContinue
        if chained { last.fingers = steps[0].gesture.fingers }
        return BindingFields(gesture: chained || steps.count == 1 ? last.gesture : steps[0].gesture, after: chained ? steps[0].gesture : nil,
                      modifiers: modifiers, apps: apps, place: place, action: action, name: name, keepPointerStill: keepPointerStill)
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
                    if showDetails { Details(steps: $steps, modifiers: $modifiers, apps: $apps, place: $place, name: $name) }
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
                Text(recording ? L10n.t("Perform the gesture on your trackpad…") : result.gestureDescription)
                    .foregroundStyle(.secondary)
                    .contentTransition(.opacity)
                Spacer()
                Button(recording ? L10n.t("Cancel") : L10n.t("Perform It Instead"), action: toggleRecording)
                    .help(L10n.t("Do the gesture on the trackpad and the sentence follows."))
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
                    Button(L10n.t("Remove step"), systemImage: "xmark.circle.fill") { withAnimation(.smooth) { _ = steps.popLast() } }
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
            Word("in apps")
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
                Button(L10n.t("And Then…"), systemImage: "plus") {
                    withAnimation(.smooth) {
                        var next = GestureDraft(.swipe(fingers: steps[0].gesture.fingers, direction: .up))
                        if case .swipe(_, .up) = steps[0].gesture { next.direction = .right }
                        steps.append(next)
                    }
                }
                .buttonStyle(.borderless)
                .help(L10n.t("Keep your fingers on the trackpad and do a second motion. The second step gets its own action."))
            }
        }
        .font(.title3)
    }


    private var appsPhrase: String {
        switch apps.count {
        case 0: L10n.t("all apps")
        case 1: System.appName(apps[0]) ?? apps[0]
        default: L10n.t("%d apps", apps.count)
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
                        Text(L10n.t("Keep the pointer still"))
                        Text(L10n.t("The pointer stays where it was while your finger slides."))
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
                Button(L10n.t("Delete…"), role: .destructive) { confirmDelete = true }
                    .confirmationDialog(L10n.t("Delete “%@”?", original.title), isPresented: $confirmDelete) {
                        Button(L10n.t("Delete"), role: .destructive) {
                            if model.update({ $0.remove(id: original.id) }) { dismiss() } else { problem = notSaved }
                        }
                    } message: {
                        Text(L10n.t("You can’t undo this. To keep it for later, switch it off instead."))
                    }
            }
            Toggle(L10n.t("Show Details"), isOn: $showDetails.animation(.smooth))
                .toggleStyle(.checkbox)
            Spacer()
            Button(L10n.t("Cancel"), role: .cancel) { dismiss() }
                .keyboardShortcut(.cancelAction)
            Button(L10n.t("Done"), action: save)
                .keyboardShortcut(.defaultAction)
                .buttonStyle(.borderedProminent)
                .disabled(action.missingField != nil)
        }
        .padding()
    }

    private var notSaved: String {
        model.canEdit ? L10n.t("Couldn’t save the config file.") : L10n.t("The config file has an error. Fix or delete it first.")
    }

    private func save() {
        var gone = false
        if !model.update({ gone = !$0.save(fields, to: original, isNew: isNew) }) {
            problem = notSaved
        } else if gone {
            problem = L10n.t("This gesture was removed from the config file meanwhile. Cancel to close.")
        } else {
            dismiss()
        }
    }
}

// MARK: Sentence parts

private struct Word: View {
    let text: String
    init(_ text: String) { self.text = text }
    var body: some View { Text(L10n.t(text)).foregroundStyle(.secondary) }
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
            Token(draft.fingers == 1 ? L10n.t("1 finger") : L10n.t("%d fingers", draft.fingers)) {
                ForEach(Array(range), id: \.self) { n in
                    Toggle(n == 1 ? L10n.t("1 finger") : L10n.t("%d fingers", n), isOn: .init(get: { draft.fingers == n }, set: { if $0 { draft.fingers = n } }))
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
            Token(L10n.t(draft.direction.rawValue)) { choices(TrackpadGesture.Direction.allCases, $draft.direction) { L10n.t($0.rawValue.capitalized) } }
        case .pinch:
            Token(draft.pinch == .pinchIn ? L10n.t("In") : L10n.t("Out")) { choices(TrackpadGesture.PinchDirection.allCases, $draft.pinch) { $0 == .pinchIn ? L10n.t("In") : L10n.t("Out") } }
        case .rotate:
            Token(draft.rotation == .clockwise ? L10n.t("clockwise") : L10n.t("counterclockwise")) {
                choices(TrackpadGesture.Rotation.allCases, $draft.rotation) { $0 == .clockwise ? L10n.t("Clockwise") : L10n.t("Counterclockwise") }
            }
        case .tipTap:
            let place: (TrackpadGesture.Side) -> String = { $0 == .middle ? L10n.t("between") : L10n.t("to the %@ of", $0.rawValue) }
            Token(place(draft.gesture.tipTapSide ?? draft.side)) {
                choices(GestureDraft.tipTapSides(resting: draft.resting), $draft.side) { place($0).capitalizedFirst }
            }
            Token(draft.resting == 1 ? L10n.t("1 resting finger") : L10n.t("%d resting fingers", draft.resting)) {
                choices(Array(TrackpadGesture.tipTapResting), $draft.resting) { $0 == 1 ? L10n.t("1 resting finger") : L10n.t("%d resting fingers", $0) }
            }
        case .edgeSwipe, .edgeSlide:
            Word(draft.kind == .edgeSwipe ? "in from the" : "along the")
            Token(L10n.t("%@ edge", L10n.t(draft.edge.rawValue))) { choices(TrackpadGesture.Edge.allCases, $draft.edge) { L10n.t($0.rawValue.capitalized) } }
        case .cornerTap, .cornerForceClick:
            Word("in the")
            Token(L10n.t("%@ corner", draft.corner.title)) { choices(TrackpadGesture.Corner.allCases, $draft.corner) { L10n.t($0.title.capitalized) } }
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
        case .control: L10n.t("Control")
        case .option: L10n.t("Option")
        case .shift: L10n.t("Shift")
        default: L10n.t("Command")
        }
    }
}

private struct AppsMenu: View {
    @SwiftUI.Binding var apps: [String]

    var body: some View {
        Toggle(L10n.t("All apps"), isOn: .init(get: { apps.isEmpty }, set: { if $0 { apps = [] } }))
        Section(L10n.t("Only in")) {
            ForEach(System.runningApps, id: \.id) { app in
                Toggle(app.name, isOn: .init(get: { apps.contains(app.id) },
                                             set: { if $0 { apps.append(app.id) } else { apps.removeAll { $0 == app.id } } }))
            }
            Button(L10n.t("Choose from Applications…")) { apps += System.chooseApps(multiple: true).filter { !apps.contains($0) } }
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

    var body: some View {
        Form {
            Section {
                TextField(L10n.t("Name"), text: $name, prompt: Text(L10n.t("Shown instead of the action")))
            }
            ForEach(steps.indices, id: \.self) { i in
                Section(steps.count > 1 ? (i == 0 ? L10n.t("First step") : L10n.t("Then")) : L10n.t("Gesture")) {
                    Picker(L10n.t("Motion"), selection: $steps[i].kind) {
                        ForEach(i == 0 ? GestureKind.allCases : [.swipe, .pinch], id: \.self) { Text($0.title) }
                    }
                    if let range = steps[i].kind.fingers, i == 0 {
                        Picker(L10n.t("Fingers"), selection: $steps[i].fingers) {
                            ForEach(Array(range), id: \.self) { Text("\($0)") }
                        }
                        .pickerStyle(.segmented)
                    }
                    GestureParameter(draft: $steps[i])
                }
            }
            Section {
                Picker(L10n.t("Where"), selection: $place) {
                    ForEach(Place.allCases, id: \.self) { Text($0.phrase.capitalizedFirst) }
                }
                LabeledContent(L10n.t("Hold keys")) {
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
                Text(L10n.t("A gesture limited to a place or to apps wins over the same gesture without a limit."))
                    .foregroundStyle(.secondary)
            }
            Section(L10n.t("Apps")) {
                if apps.isEmpty { Text(L10n.t("All apps")).foregroundStyle(.secondary) }
                ForEach(apps, id: \.self) { id in
                    HStack {
                        AppLabel(bundleID: id)
                        Spacer()
                        Button(L10n.t("Remove"), systemImage: "minus.circle") { apps.removeAll { $0 == id } }
                            .labelStyle(.iconOnly)
                            .buttonStyle(.borderless)
                    }
                }
                Menu(L10n.t("Add App")) { AppsMenu(apps: $apps) }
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
                    Button(L10n.t("Open Trackpad Settings…")) { NSWorkspace.shared.open(System.trackpadSettings) }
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
        case .swipe: L10n.t("swipe")
        case .tap: L10n.t("tap")
        case .doubleTap: L10n.t("double-tap")
        case .hold: L10n.t("rest fingers still")
        case .click: L10n.t("click")
        case .forceClick: L10n.t("force click")
        case .forceSwipe: L10n.t("force click and swipe")
        case .pinch: L10n.t("pinch")
        case .rotate: L10n.t("rotate")
        case .tipTap: L10n.t("TipTap")
        case .edgeSwipe: L10n.t("swipe")
        case .edgeSlide: L10n.t("slide")
        case .cornerTap: L10n.t("tap")
        case .cornerForceClick: L10n.t("force click")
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
