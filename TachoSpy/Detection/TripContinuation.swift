import CoreLocation
import Foundation

/// Časové okno samo nestačí. Spojujeme jen poslední předběžně ukončenou
/// jízdu s kvalitními koncovými body poblíž sebe; mezera zůstává novým úsekem.
enum TripContinuation {
    static let maximumDistanceMeters = 200.0

    static func joined(previous: Trip, next: Trip, window: TimeInterval) -> Trip? {
        guard previous.isProvisionalEnd, let end = previous.endedAt,
              next.endedAt == nil, !next.isProvisionalEnd,
              window.isFinite, window > 0,
              next.startedAt > end, next.startedAt.timeIntervalSince(end) <= window,
              let last = previous.route.last, let first = next.route.first,
              last.isValid, first.isValid,
              last.horizontalAccuracy <= 100, first.horizontalAccuracy <= 100,
              end.timeIntervalSince(last.timestamp) >= 0,
              end.timeIntervalSince(last.timestamp) <= 30,
              first.timestamp.timeIntervalSince(next.startedAt) >= 0,
              first.timestamp.timeIntervalSince(next.startedAt) <= 30,
              previous.route.count + next.route.count <= RouteFilter.maximumPoints else { return nil }
        let distance = CLLocation(latitude: last.latitude, longitude: last.longitude)
            .distance(from: CLLocation(latitude: first.latitude, longitude: first.longitude))
        guard distance <= maximumDistanceMeters else { return nil }
        var result = previous
        result.endedAt = nil
        result.isProvisionalEnd = false
        var route = next.route
        route[0].startsNewSegment = true
        result.route.append(contentsOf: route)
        guard (try? result.validate()) != nil else { return nil }
        return result
    }
}
