import SwiftUI

struct DetectionSettingsView: View {
    let recorder: RecordingController
    @Environment(\.dismiss) private var dismiss
    @State private var draft: DetectionSettingsDraft?
    @FocusState private var focusedField: DetectionParameter?

    var body: some View {
        Form {
            Section {
                Text("Experimentální prahy upravuj před vyjetím. Rychlost není jediným kritériem; detekce vyhodnocuje také pohyb a dostupnost polohy.")
                if !recorder.canChangeSettings {
                    Text("Úpravy jsou dostupné pouze při vypnuté detekci a bez rozpracované jízdy.")
                        .foregroundStyle(.secondary)
                }
            }

            if draft != nil {
                Section("Rychlosti a časy") {
                    ForEach(DetectionParameter.allCases) { field in
                        VStack(alignment: .leading, spacing: 6) {
                            Text(field.title)
                            TextField(field.title, text: Binding(
                                get: { draft?.values[field] ?? "" },
                                set: { draft?.values[field] = $0 }
                            ))
                            .focused($focusedField, equals: field)
                            .textFieldStyle(.roundedBorder)
                            .accessibilityIdentifier(field.rawValue)
                            #if os(iOS)
                            .keyboardType(.decimalPad)
                            #endif
                        }
                    }
                }
                .disabled(!recorder.canChangeSettings)

                Section {
                    Text("Prodleva upozornění platí jen při zapnuté volbě tichého upozornění na úvodní obrazovce. Upozornění musí být dříve než předběžný konec; okno spojení musí být delší než předběžný konec.")
                    if let message = draft?.validationMessage(preserving: recorder.settings) {
                        Text(message).foregroundStyle(.red)
                    }
                    if let issue = recorder.settingsIssue {
                        Text(issue).foregroundStyle(.red)
                    }
                    Button("Obnovit výchozí prahy") {
                        focusedField = nil
                        draft = DetectionSettingsDraft(settings: DetectionSettings())
                    }
                    .disabled(!recorder.canChangeSettings)
                    Text("Obnovení vyplní 20 km/h, 20 s, 3 km/h, 60 s, 180 s a 15 min. Volbu zapnutí upozornění zachová. Změny potvrď tlačítkem Uložit.")
                        .font(.footnote).foregroundStyle(.secondary)
                    Button { save() } label: {
                        Text("Uložit nastavení")
                            .frame(maxWidth: .infinity)
                            .contentShape(Rectangle())
                    }
                        .buttonStyle(.borderedProminent)
                        .disabled(!recorder.canChangeSettings
                                  || draft?.validationMessage(preserving: recorder.settings) != nil)
                    if recorder.isBusy { ProgressView("Ukládání…") }
                }
            }
        }
        .navigationTitle("Nastavení detekce")
        .navigationBarBackButtonHidden(recorder.isBusy)
        .onAppear {
            if draft == nil { draft = DetectionSettingsDraft(settings: recorder.settings) }
        }
        #if os(iOS)
        .toolbar {
            ToolbarItemGroup(placement: .keyboard) {
                Spacer()
                Button("Hotovo") { focusedField = nil }
            }
        }
        #endif
    }

    private func save() {
        focusedField = nil
        guard let updated = try? draft?.validatedSettings(preserving: recorder.settings) else { return }
        recorder.saveDetectionSettings(updated) { success in
            if success { dismiss() }
        }
    }
}
