import SwiftUI

struct AutomaticControls: View {
    let recorder: RecordingController

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Divider()
            Text("Automatická detekce")
                .font(.headline)
            Text("Před vyjetím můžeš zapnout experimentální detekci podle rychlosti a rozpoznaného pohybu. Po zapnutí pokračuje i na pozadí, dokud ji nevypneš nebo aplikaci neukončí systém.")
                .font(.footnote)
            if recorder.automaticEnabled {
                Button("Vypnout automatickou detekci") { recorder.disableAutomatic() }
                    .disabled(recorder.isBusy)
                Text("Vypnutí detekce neukončí rozpracovanou jízdu. Pro zastavení veškerého příjmu polohy ukonči také jízdu.")
                    .font(.footnote)
            } else {
                Button("Zapnout automatickou detekci") { recorder.enableAutomatic() }
                    .buttonStyle(.bordered)
                    .disabled(!recorder.canEnableAutomatic)
            }
            switch recorder.motionPermission {
            case .unavailable:
                Text("Rozpoznávání pohybu není na tomto zařízení dostupné. Použij ruční záznam.")
            case .denied, .restricted:
                Text("Přístup k pohybu není povolen. Zkontroluj Nastavení → Soukromí a zabezpečení → Pohyb a kondice. Ruční záznam zůstává dostupný.")
            case .notDetermined:
                Text("Přístup k pohybu si aplikace vyžádá při zapnutí detekce.")
                    .font(.footnote)
            case .authorized:
                Text("Přístup k pohybu je povolen.")
                    .font(.footnote)
            }
            if recorder.stopReminderVisible {
                Text("Pozorováno zastavení. Jízda zatím pokračuje.")
            }
        }
    }
}
