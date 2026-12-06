import Foundation

struct RoutePoint: Codable, Equatable, Sendable {
    let latitude: Double
    let longitude: Double
    let timestamp: Date
    let horizontalAccuracy: Double
    let speedMetersPerSecond: Double?
    var startsNewSegment = false

    var isValid: Bool {
        latitude.isFinite && (-90...90).contains(latitude)
            && longitude.isFinite && (-180...180).contains(longitude)
            && timestamp.timeIntervalSinceReferenceDate.isFinite
            && horizontalAccuracy.isFinite && horizontalAccuracy >= 0
            && (speedMetersPerSecond.map { $0.isFinite && $0 >= 0 } ?? true)
    }
}

/// Filtr kvality vzorků, nikoli detekce jízdy nebo zastavení.
enum RouteFilter {
    static let maximumPoints = 10_000

    static func accepted(_ point: RoutePoint, for trip: Trip, now: Date) -> Bool {
        guard point.isValid, point.horizontalAccuracy <= 100,
              point.timestamp >= trip.startedAt,
              point.timestamp <= now,
              now.timeIntervalSince(point.timestamp) <= 30,
              trip.route.count < maximumPoints else { return false }
        if let previous = trip.route.last {
            return point.timestamp.timeIntervalSince(previous.timestamp) >= 5
        }
        return true
    }
}
