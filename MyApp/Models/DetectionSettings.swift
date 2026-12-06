import Foundation

enum DetectionSettingsError: Error, Equatable {
    case invalidSpeed
    case invalidDuration
    case invalidTimingOrder
}

/// Experimentální parametry. Samy o sobě neprovádějí detekci ani neplánují oznámení.
struct DetectionSettings: Codable, Equatable, Sendable {
    var drivingSpeedKmh: Double = 20
    var movementConfirmationSeconds: TimeInterval = 20
    var stoppedSpeedKmh: Double = 3
    var stopNotificationEnabled: Bool = false
    var stopNotificationSeconds: TimeInterval = 60
    var provisionalEndSeconds: TimeInterval = 180
    var mergeWindowSeconds: TimeInterval = 15 * 60

    func validate() throws {
        guard drivingSpeedKmh.isFinite, stoppedSpeedKmh.isFinite,
              stoppedSpeedKmh >= 0, drivingSpeedKmh > stoppedSpeedKmh else {
            throw DetectionSettingsError.invalidSpeed
        }
        let durations = [
            movementConfirmationSeconds, stopNotificationSeconds,
            provisionalEndSeconds, mergeWindowSeconds
        ]
        guard durations.allSatisfy({ $0.isFinite && $0 > 0 }) else {
            throw DetectionSettingsError.invalidDuration
        }
        guard stopNotificationSeconds < provisionalEndSeconds,
              provisionalEndSeconds < mergeWindowSeconds else {
            throw DetectionSettingsError.invalidTimingOrder
        }
    }
}
