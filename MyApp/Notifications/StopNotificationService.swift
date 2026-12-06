import Foundation
import UserNotifications

@MainActor
protocol StopNotificationService: AnyObject {
    func requestPermission() async throws -> Bool
    func sendStopReminder() async throws
    func cancel()
}

@MainActor
final class LocalStopNotificationService: StopNotificationService {
    private let center = UNUserNotificationCenter.current()
    private var generation = 0
    static let identifier = "tachosmirak.observed-stop"

    func requestPermission() async throws -> Bool {
        // Nežádáme o zvuky ani odznaky.
        try await center.requestAuthorization(options: [.alert])
    }

    static func request() -> UNNotificationRequest {
        let content = UNMutableNotificationContent()
        content.title = String(localized: "Pozorováno zastavení")
        content.body = String(localized: "Jízda zatím pokračuje. Přehled zkontroluj až po bezpečném zaparkování.")
        content.sound = nil
        content.badge = nil
        // Žádné polohy, ID jízdy ani trasu do oznámení nevkládáme.
        return UNNotificationRequest(identifier: identifier, content: content, trigger: nil)
    }

    func sendStopReminder() async throws {
        let current = generation
        let settings = await center.notificationSettings()
        guard current == generation else { return }
        guard settings.authorizationStatus == .authorized || settings.authorizationStatus == .provisional else {
            throw StopNotificationError.notAuthorized
        }
        try await center.add(Self.request())
        // Vypnutí nebo rozjezd během asynchronního doručování ruší i hotový požadavek.
        if current != generation { removeReminder() }
    }

    func cancel() {
        generation += 1
        removeReminder()
    }

    private func removeReminder() {
        center.removePendingNotificationRequests(withIdentifiers: [Self.identifier])
        center.removeDeliveredNotifications(withIdentifiers: [Self.identifier])
    }
}

enum StopNotificationError: Error {
    case notAuthorized
}
