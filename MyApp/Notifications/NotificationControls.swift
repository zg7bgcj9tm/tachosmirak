import SwiftUI

struct NotificationControls: View {
    let recorder: RecordingController

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Divider()
            Text("Tiché upozornění při zastavení").font(.headline)
            Text("Po \(recorder.settings.stopNotificationSeconds, format: .number) sekundách pozorovaného zastavení. Na pozadí oznámení bez zvuku, v otevřené aplikaci zpráva na obrazovce. Nevyžaduje reakci.")
                .font(.footnote)
            Button(recorder.settings.stopNotificationEnabled ? "Vypnout tiché upozornění" : "Zapnout tiché upozornění") {
                recorder.setStopNotificationsEnabled(!recorder.settings.stopNotificationEnabled)
            }
            .buttonStyle(.bordered)
            .disabled(!recorder.canChangeNotifications)
            Text(recorder.settings.stopNotificationEnabled ? "Volba je zapnutá. Doručení závisí na nastavení iOS a režimu Soustředění." : "Volba je vypnutá.")
                .font(.footnote).foregroundStyle(.secondary)
            if !recorder.canChangeNotifications {
                Text("Volbu uprav před vyjetím, při vypnuté detekci a bez rozpracované jízdy.")
                    .font(.footnote)
            }
            if let issue = recorder.notificationIssue {
                Text(issue).font(.footnote).foregroundStyle(.red)
            }
        }
    }
}
