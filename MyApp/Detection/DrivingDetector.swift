import Foundation

enum MotionKind: Sendable {
    case automotive, stationary, other, unknown
}

/// Core Motion posílá změny stavu, nikoli pravidelné vzorky.
/// Stav platí pouze během nepřerušeného aktivního odběru s oprávněním.
struct MotionEvidence: Sendable {
    let kind: MotionKind
    let receivedAt: Date
}

enum DrivingEvent: Equatable {
    case start(startedAt: Date, route: [RoutePoint])
    case stopReminder
    case provisionalEnd(at: Date)
}

/// Čistý stavový automat. Čas přibývá jen mezi použitelnými pozorováními GPS.
/// Žádné rozhodnutí nevzniká pouze uplynutím času bez dat.
struct DrivingDetector {
    let settings: DetectionSettings
    private var lastObservation: Date?
    private var movementSince: Date?
    private var stoppedSince: Date?
    private var candidateRoute: [RoutePoint] = []
    private var reminderSent = false
    var hasStopReminder: Bool { reminderSent && stoppedSince != nil }

    init(settings: DetectionSettings) throws {
        try settings.validate()
        self.settings = settings
    }

    mutating func resetEvidence() {
        lastObservation = nil
        movementSince = nil
        stoppedSince = nil
        candidateRoute = []
        reminderSent = false
    }

    mutating func observe(_ point: RoutePoint, motion: MotionEvidence?, now: Date, isRecording: Bool) -> DrivingEvent? {
        guard point.isValid, point.horizontalAccuracy <= 100,
              point.timestamp <= now, now.timeIntervalSince(point.timestamp) <= 30,
              let speed = point.speedMetersPerSecond,
              let motion, motion.kind != .unknown,
              motion.receivedAt.timeIntervalSinceReferenceDate.isFinite,
              motion.receivedAt <= point.timestamp else {
            resetEvidence()
            return nil
        }
        if let previous = lastObservation {
            guard point.timestamp > previous else { return nil }
            if point.timestamp.timeIntervalSince(previous) > 30 { resetEvidence() }
        }
        lastObservation = point.timestamp
        let speedKmh = speed * 3.6

        if !isRecording {
            stoppedSince = nil
            reminderSent = false
            guard speedKmh >= settings.drivingSpeedKmh, motion.kind == .automotive else {
                movementSince = nil
                candidateRoute = []
                return nil
            }
            if movementSince == nil { movementSince = point.timestamp }
            if candidateRoute.last.map({ point.timestamp.timeIntervalSince($0.timestamp) >= 5 }) ?? true {
                var sample = point
                sample.startsNewSegment = candidateRoute.isEmpty
                candidateRoute.append(sample)
                if candidateRoute.count > RouteFilter.maximumPoints {
                    candidateRoute.removeFirst()
                    candidateRoute[0].startsNewSegment = true
                }
            }
            if let began = movementSince,
               point.timestamp.timeIntervalSince(began) >= settings.movementConfirmationSeconds {
                let event = DrivingEvent.start(startedAt: began, route: candidateRoute)
                resetEvidence()
                return event
            }
        } else {
            movementSince = nil
            candidateRoute = []
            guard speedKmh <= settings.stoppedSpeedKmh, motion.kind == .stationary else {
                stoppedSince = nil
                reminderSent = false
                return nil
            }
            if stoppedSince == nil { stoppedSince = point.timestamp }
            guard let stoppedSince else { return nil }
            let observed = point.timestamp.timeIntervalSince(stoppedSince)
            if observed >= settings.provisionalEndSeconds {
                resetEvidence()
                return .provisionalEnd(at: point.timestamp)
            }
            if settings.stopNotificationEnabled && !reminderSent && observed >= settings.stopNotificationSeconds {
                reminderSent = true
                return .stopReminder
            }
        }
        return nil
    }
}
