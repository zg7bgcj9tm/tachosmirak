import SwiftUI

struct ContentView: View {
    let recorder: RecordingController
    private let version = Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "—"

    var body: some View {
        NavigationStack {
        ScrollView {
            VStack(alignment: .leading, spacing: 24) {
                AppHeader(version: version)
                NavigationLink {
                    TripHistoryView(recorder: recorder)
                } label: {
                    Label("Uložené jízdy (\(recorder.completedCount))", systemImage: "list.bullet.rectangle")
                }
                .buttonStyle(.bordered)
                NavigationLink {
                    DetectionSettingsView(recorder: recorder)
                } label: {
                    Label("Nastavení detekce", systemImage: "gearshape")
                }
                .buttonStyle(.bordered)
                .disabled(!recorder.isLoaded)
                RecordingControls(recorder: recorder)
                AutomaticControls(recorder: recorder)
                NotificationControls(recorder: recorder)
                TripSummary(
                    count: recorder.completedCount,
                    lastTrip: recorder.lastCompletedTrip
                )
            }
            .frame(maxWidth: 560)
            .padding(24)
            .frame(maxWidth: .infinity)
        }
        .navigationTitle("Tachošmírák")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .principal) {
                Label("Tachošmírák", systemImage: "car.fill")
                    .labelStyle(.titleAndIcon)
                    .font(.headline)
                    .accessibilityAddTraits(.isHeader)
            }
        }
        .task { recorder.load() }
        }
        .environment(\.locale, Locale(identifier: "cs_CZ"))
    }
}

private struct AppHeader: View {
    let version: String

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Osobní deník jízd autem")
                .font(.title3)
            Text("Verze \(version) · Experimentální deník")
                .font(.subheadline)
                .foregroundStyle(.secondary)
            Text("Spusť před vyjetím a ukonči až po zaparkování. Během jízdy telefon neobsluhuj.")
            Text("Zapnutý záznam nebo detekce používá polohu i při zamčení a na pozadí. iOS zobrazuje indikátor polohy. Po vynuceném ukončení aplikaci znovu otevři.")
                .font(.footnote)
                .foregroundStyle(.secondary)
        }
    }
}

private struct RecordingControls: View {
    let recorder: RecordingController

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text(recorder.status)
                .font(.headline)
                .accessibilityAddTraits(.isHeader)

            if let problem = recorder.problem {
                Text(problem)
                    .foregroundStyle(.red)
                if !recorder.isLoaded {
                    Button("Znovu načíst deník") { recorder.load() }
                        .disabled(recorder.isBusy)
                } else if recorder.storageFailed {
                    Button("Zkusit znovu uložit") { recorder.retrySave() }
                        .disabled(recorder.isBusy)
                }
            }


            if let trip = recorder.activeTrip {
                Text("Začátek: \(trip.startedAt, format: .dateTime.day().month().year().hour().minute())")
                Text("Bodů trasy: \(trip.route.count)")
                if let point = trip.route.last {
                    Text("Poslední bod: \(point.timestamp, format: .dateTime.hour().minute().second())")
                        .font(.footnote)
                } else {
                    Text("Zatím bez použitelného bodu GPS.")
                }
                if recorder.canResume {
                    Button("Pokračovat v záznamu") { recorder.resume() }
                        .buttonStyle(.borderedProminent)
                }
                Button("Ukončit jízdu po zaparkování") { recorder.finish() }
                    .buttonStyle(.bordered)
                    .disabled(recorder.isBusy || trip.endedAt != nil)
            } else {
                Button("Spustit jízdu před vyjetím") { recorder.start() }
                    .buttonStyle(.borderedProminent)
                    .disabled(!recorder.canStart)
            }

            PermissionControls(recorder: recorder)

            if recorder.isBusy {
                ProgressView("Ukládání nebo načítání…")
            }
        }
    }
}

private struct TripSummary: View {
    let count: Int
    let lastTrip: Trip?

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Divider()
            Text("Ukončené jízdy: \(count)")
                .font(.headline)
            if let trip = lastTrip, let end = trip.endedAt {
                Text(trip.isProvisionalEnd ? "Předběžně ukončená jízda" : "Poslední uložená jízda")
                if trip.isProvisionalEnd {
                    Text("Další automaticky rozpoznaná jízda může navázat v nastaveném časovém okně, pokud začne poblíž místa zastavení.")
                        .font(.footnote)
                }
                Text(trip.startedAt, format: .dateTime.day().month().year().hour().minute())
                Text("Ukončení: \(end, format: .dateTime.day().month().year().hour().minute())")
                Text("Uložených bodů: \(trip.route.count)")
                if trip.route.isEmpty {
                    Text("Trasa nebyla zachycena.")
                }
            } else {
                Text("Zatím žádná ukončená jízda.")
                    .foregroundStyle(.secondary)
            }
        }
    }
}

private struct PermissionControls: View {
    let recorder: RecordingController

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            switch recorder.permission {
            case .notDetermined:
                Text("Pro záznam a detekci povol polohu při používání aplikace.")
                Button("Povolit polohu") { recorder.requestPermission() }
                    .buttonStyle(.bordered)
            case .denied, .restricted:
                Text("Poloha není povolena. Před vyjetím ji můžeš povolit v Nastavení → Soukromí a zabezpečení → Polohové služby → Tachošmírák. Při systémovém omezení změnu nemusí být možné provést.")
            case .authorized:
                Text("Poloha povolena. Pro použitelnou trasu zapni také Přesnou polohu v Nastavení.")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }
        }
    }
}
