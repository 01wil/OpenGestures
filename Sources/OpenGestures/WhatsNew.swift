// SPDX-License-Identifier: GPL-3.0-or-later

import AppCore
import Config
import Localization
import Model
import SwiftUI

/// Shown once after an update that brought new presets. They arrived switched off; each group turns on with
/// one click, and everything stays findable in Settings afterwards.
struct WhatsNewView: View {
    @Environment(AppModel.self) private var model
    let added: [GestureBinding]
    let close: () -> Void

    var body: some View {
        let groups = GestureCategory.allCases.compactMap { c -> (GestureCategory, [GestureBinding])? in
            let list = added.filter { GestureCategory.of($0) == c }
            return list.isEmpty ? nil : (c, list)
        }
        VStack(spacing: 0) {
            VStack(spacing: Design.spacing) {
                Image(nsImage: NSApp.applicationIconImage).resizable().frame(width: 56, height: 56)
                Text(L10n.t("New in OpenGestures %@", System.version)).font(.title2).bold()
                Text(L10n.t("These gestures are ready but switched off, so nothing you’re used to changed. Turn on what you like, or later in Settings."))
                    .multilineTextAlignment(.center)
                    .foregroundStyle(.secondary)
                    .frame(maxWidth: 420)
            }
            .padding(.top, Design.spacing * 3)
            .padding(.bottom, Design.spacing * 2)
            Form {
                ForEach(groups, id: \.0) { category, list in
                    Section {
                        ForEach(list) { b in
                            HStack(spacing: Design.spacing * 1.5) {
                                GestureDrawing(gesture: b.gesture, after: b.after)
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(b.title)
                                    Text(b.gestureDescription).font(.subheadline).foregroundStyle(.secondary).lineLimit(1)
                                }
                                Spacer()
                                Toggle(L10n.t("On"), isOn: .init(get: { enabled(b) }, set: { on in model.update { $0.setEnabled(on, id: b.id) } }))
                                    .labelsHidden().toggleStyle(.switch).controlSize(.small)
                            }
                        }
                    } header: {
                        HStack {
                            Label(category.title, systemImage: category.symbol)
                            Spacer()
                            Button(L10n.t("Turn On All")) { model.update { c in for b in list { c.setEnabled(true, id: b.id) } } }
                                .controlSize(.small)
                                .disabled(list.allSatisfy(enabled))
                        }
                    }
                }
            }
            .formStyle(.grouped)
            Divider()
            HStack {
                Spacer()
                Button(L10n.t("Done"), action: close).keyboardShortcut(.defaultAction).buttonStyle(.borderedProminent)
            }
            .padding()
        }
        .frame(width: Design.sheetWidth, height: 620)
    }

    private func enabled(_ b: GestureBinding) -> Bool {
        model.config.bindings.first { $0.id == b.id }?.enabled ?? false
    }
}
