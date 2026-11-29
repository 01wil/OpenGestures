// SPDX-License-Identifier: GPL-3.0-or-later

import AppCore
import Config
import Model
import SwiftUI

typealias GestureBinding = Model.Binding

/// Validator warnings and macOS gesture clashes for a set of bindings, as one list of calm notes.
struct Notes {
    var messages: [String] = []
    var hasConflict = false

    @MainActor init(_ bindings: [GestureBinding], only id: GestureBinding.ID? = nil) {
        let warnings = Validator.warnings(for: bindings).map { ($0.bindingIDs, $0.message) }
        let conflicts = SystemGestureConflicts.findOnThisMac(bindings).map { ($0.bindingIDs, $0.message) }
        for (ids, message) in warnings + conflicts where id.map(ids.contains) ?? true {
            messages.append(message)
        }
        hasConflict = conflicts.contains { ids, _ in id.map(ids.contains) ?? true }
    }
}

struct NotesSection: View {
    let notes: Notes

    var body: some View {
        if !notes.messages.isEmpty {
            Section {
                ForEach(notes.messages, id: \.self) { Label($0, systemImage: "exclamationmark.triangle") }
                if notes.hasConflict {
                    Button("Open Trackpad Settings…") { NSWorkspace.shared.open(System.trackpadSettings) }
                }
            }
            .foregroundStyle(.secondary)
        }
    }
}

/// The gestures of one category (or all, in sections), each a row with its drawing and a switch.
struct GestureList: View {
    let category: GestureCategory
    @Environment(AppModel.self) private var model
    @ViewState private var editing: Editing?
    @ViewState private var search = ""
    /// A gesture just switched on shares its trigger with these; the dialog offers to switch them off.
    @ViewState private var clash: (on: GestureBinding, others: [GestureBinding])?
    @ViewState private var deleting: GestureBinding?
    // Plain flags for the dialogs: Swift 6.3 crashes compiling Binding(get:set:) closures here.
    @ViewState private var confirmingDelete = false
    @ViewState private var showingClash = false

    struct Editing: Identifiable {
        var binding: GestureBinding
        var isNew: Bool
        var id: GestureBinding.ID { binding.id }
    }

    var body: some View {
        let bindings = filtered
        let sections = category == .all
            ? GestureCategory.allCases.dropFirst().compactMap { c in
                let list = bindings.filter { GestureCategory.of($0) == c }
                return list.isEmpty ? nil : (c, list)
            }
            : [(category, bindings)]
        Group {
            if model.config.bindings.isEmpty && model.canEdit {
                ContentUnavailableView {
                    Label("No Gestures", systemImage: "hand.draw")
                } description: {
                    Text("Add a gesture to switch windows, open apps or press shortcuts.")
                } actions: {
                    Button("New Gesture…", action: add)
                }
            } else if bindings.isEmpty {
                ContentUnavailableView.search(text: search)
            } else {
                Form {
                    Banners()
                    ForEach(sections, id: \.0) { c, list in
                        Section {
                            ForEach(list) { b in
                                GestureRow(binding: b, waiting: model.pending.contains { $0.id == b.id }) { on in toggle(b, on) }
                                    .contentShape(Rectangle())
                                    .onTapGesture { if model.canEdit { editing = Editing(binding: b, isNew: false) } }
                                    .contextMenu {
                                        Button("Edit…") { editing = Editing(binding: b, isNew: false) }
                                        Button("Duplicate") { duplicate(b) }
                                        Divider()
                                        Button("Delete…", role: .destructive) {
                                            deleting = b
                                            confirmingDelete = true
                                        }
                                    }
                                    .disabled(!model.canEdit)
                            }
                        } header: {
                            if category == .all || c.note != nil {
                                VStack(alignment: .leading, spacing: Design.spacing / 2) {
                                    if category == .all { Text(c.title) }
                                    if let note = c.note { Text(note).font(.subheadline).foregroundStyle(.secondary).textCase(nil) }
                                }
                            }
                        }
                    }
                }
                .formStyle(.grouped)
            }
        }
        .navigationTitle(category.title)
        .searchable(text: $search, placement: .toolbar, prompt: "Search gestures")
        .toolbar {
            ToolbarItem(placement: .primaryAction) {
                Button("New Gesture", systemImage: "plus", action: add).disabled(!model.canEdit)
            }
        }
        .sheet(item: $editing) { GestureEditor(binding: $0.binding, isNew: $0.isNew) }
        .confirmationDialog("Delete “\(deleting?.title ?? "")”?", isPresented: $confirmingDelete, presenting: deleting) { b in
            Button("Delete", role: .destructive) { model.update { $0.remove(id: b.id) } }
        } message: { _ in
            Text("You can’t undo this. To keep it for later, switch it off instead.")
        }
        .confirmationDialog(clashTitle, isPresented: $showingClash) {
            if let clash {
                Button("Turn Off \(clash.others.count == 1 ? "the Other" : "the Others")") {
                    model.update { c in for o in clash.others { c.setEnabled(false, id: o.id) } }
                }
                Button("Keep Both", role: .cancel) {}
            }
        } message: {
            Text("Only the first one runs while both are on.")
        }
    }

    private var clashTitle: String {
        guard let clash else { return "" }
        let names = clash.others.map { "“\($0.title)”" }.joined(separator: ", ")
        return "\(names) uses the same gesture as “\(clash.on.title)”."
    }

    private var filtered: [GestureBinding] {
        let all = model.config.bindings.filter(category.contains)
        let q = search.trimmingCharacters(in: .whitespaces).lowercased()
        guard !q.isEmpty else { return all }
        return all.filter { "\($0.title) \($0.gestureDescription)".lowercased().contains(q) }
    }

    private func toggle(_ b: GestureBinding, _ on: Bool) {
        model.setEnabled(on, id: b.id)
        guard on else { return }
        let others = model.config.bindings.filter { $0.id != b.id && $0.enabled && Self.sameTrigger($0, b) }
        if !others.isEmpty {
            clash = (b, others)
            showingClash = true
        }
    }

    private static func sameTrigger(_ a: GestureBinding, _ b: GestureBinding) -> Bool {
        guard a.gesture == b.gesture, a.after == b.after, a.modifiers == b.modifiers, a.place == b.place else { return false }
        return (a.isGlobal && b.isGlobal) || !Set(a.apps).isDisjoint(with: b.apps)
    }

    private func duplicate(_ b: GestureBinding) {
        var copy = b
        copy.id = UUID()
        copy.enabled = false
        model.update { $0.bindings.append(copy) }
        editing = Editing(binding: copy, isNew: false)
    }

    private func add() {
        editing = Editing(binding: GestureBinding(gesture: .swipe(fingers: 3, direction: .up), action: .nextWindow), isNew: true)
    }
}

/// The config file's state and actions waiting for approval, above the list.
struct Banners: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        if let error = model.configError {
            Section {
                Label(error, systemImage: "xmark.octagon").foregroundStyle(.red)
                Text("Your last working gestures stay active. Fix the file and it reloads by itself, or delete it to start over.")
                    .foregroundStyle(.secondary)
            }
        }
        if !model.pending.isEmpty {
            Section {
                Label("\(model.pending.count) action\(model.pending.count == 1 ? "" : "s") from the config file \(model.pending.count == 1 ? "is" : "are") waiting for your approval. Until you allow \(model.pending.count == 1 ? "it" : "them"), nothing happens.", systemImage: "hand.raised")
                Button("Review…", action: model.reviewPending)
            }
            .foregroundStyle(.secondary)
        }
    }
}

struct ScopeHeader: View {
    let apps: [String]

    var body: some View {
        if apps.isEmpty {
            Text("All Apps")
        } else {
            HStack(spacing: Design.spacing) {
                ForEach(apps, id: \.self) { AppLabel(bundleID: $0) }
            }
        }
    }
}

struct AppLabel: View {
    let bundleID: String

    var body: some View {
        Label {
            Text(System.appName(bundleID) ?? bundleID)
        } icon: {
            Image(nsImage: System.appIcon(bundleID)).resizable().frame(width: Design.appIcon, height: Design.appIcon)
        }
    }
}

struct GestureRow: View {
    let binding: GestureBinding
    var waiting = false
    let setEnabled: @MainActor @Sendable (Bool) -> Void
    @Environment(AppModel.self) private var model
    @ViewState private var showNotes = false

    var body: some View {
        let notes = Notes(model.config.bindings, only: binding.id)
        HStack(spacing: Design.spacing * 1.5) {
            GestureDrawing(gesture: binding.gesture, after: binding.after, animate: binding.enabled)
                .opacity(binding.enabled ? 1 : 0.55)
            VStack(alignment: .leading, spacing: 2) {
                Text(waiting ? "Waiting for approval" : binding.title)
                    .foregroundStyle(binding.enabled ? .primary : .secondary)
                HStack(spacing: Design.spacing / 2) {
                    if let symbol = binding.place.symbol { Image(systemName: symbol) }
                    Text(binding.gestureDescription)
                }
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .lineLimit(1)
            }
            Spacer(minLength: Design.spacing)
            // Apps that aren't installed have no icon worth showing; a long list ends in a count.
            let installed = binding.apps.filter { System.appName($0) != nil }
            ForEach(installed.prefix(3), id: \.self) { id in
                Image(nsImage: System.appIcon(id)).resizable().frame(width: Design.appIcon, height: Design.appIcon)
                    .help(System.appName(id) ?? id)
            }
            if installed.count > 3 {
                Text("+\(installed.count - 3)").font(.subheadline).foregroundStyle(.secondary)
                    .help(installed.dropFirst(3).map { System.appName($0) ?? $0 }.joined(separator: ", "))
            }
            if !notes.messages.isEmpty, binding.enabled {
                Button { showNotes.toggle() } label: {
                    Label("Note", systemImage: "exclamationmark.triangle").labelStyle(.iconOnly).foregroundStyle(.orange)
                }
                .buttonStyle(.borderless)
                .help(notes.messages.joined(separator: "\n"))
                .popover(isPresented: $showNotes, arrowEdge: .bottom) {
                    VStack(alignment: .leading, spacing: Design.spacing) {
                        ForEach(notes.messages, id: \.self) { Text($0) }
                        if notes.hasConflict {
                            Button("Open Trackpad Settings…") { NSWorkspace.shared.open(System.trackpadSettings) }
                        }
                    }
                    .padding()
                    .frame(width: 300)
                }
            }
            // A closure literal, not the function value: Swift 6.3 crashes converting the latter.
            Toggle("On", isOn: .init(get: { binding.enabled }, set: { on in setEnabled(on) }))
                .labelsHidden()
                .toggleStyle(.switch)
                .controlSize(.small)
        }
        .padding(.vertical, 2)
        .accessibilityElement(children: .combine)
    }
}

extension GestureBinding {
    /// The row title: the user's name for it, or what it does.
    @MainActor var title: String {
        if let name, !name.isEmpty { return name }
        // A shipped gesture with its shipped action keeps its shipped name.
        if let preset = Preset.preset(for: id)?.binding, preset.action == action, let name = preset.name { return name }
        return action.summary(appName: System.appName)
    }
}

struct ModifierChip: View {
    let symbol: String

    var body: some View {
        Text(symbol)
            .padding(.horizontal, Design.chipPadding)
            .background(.quaternary, in: RoundedRectangle(cornerRadius: Design.chipRadius))
    }
}
