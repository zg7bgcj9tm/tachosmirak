import CoreLocation
import Foundation

struct RouteSegment: Identifiable {
    let id: Int
    var points: [RoutePoint]
    var coordinates: [CLLocationCoordinate2D] {
        points.map { CLLocationCoordinate2D(latitude: $0.latitude, longitude: $0.longitude) }
    }
}

/// Součet pouze uvnitř pozorovaných úseků, nikdy přes výpadek či přestávku.
struct RouteSummary {
    let segments: [RouteSegment]
    let distanceMeters: Double
    var hasMeasuredDistance: Bool { segments.contains { $0.points.count > 1 } }

    init(points: [RoutePoint]) {
        var segments: [RouteSegment] = []
        var previous: RoutePoint?
        var distance = 0.0
        for (index, point) in points.enumerated() {
            guard point.isValid else { previous = nil; continue }
            let continuous = previous.map {
                !point.startsNewSegment && point.timestamp > $0.timestamp
                    && point.timestamp.timeIntervalSince($0.timestamp) <= 30
            } ?? false
            if continuous, let previous, !segments.isEmpty {
                distance += CLLocation(latitude: previous.latitude, longitude: previous.longitude)
                    .distance(from: CLLocation(latitude: point.latitude, longitude: point.longitude))
                segments[segments.count - 1].points.append(point)
            } else {
                segments.append(RouteSegment(id: index, points: [point]))
            }
            previous = point
        }
        self.segments = segments
        distanceMeters = distance
    }
}
