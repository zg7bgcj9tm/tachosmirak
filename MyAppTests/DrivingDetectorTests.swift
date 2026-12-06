import Foundation
import Testing
@testable import MyApp

struct DrivingDetectorTests {
    private let origin = Date(timeIntervalSince1970: 10_000)

    private func point(_ seconds: Double, speed: Double? = 20) -> RoutePoint {
        RoutePoint(latitude: 48, longitude: 17, timestamp: origin.addingTimeInterval(seconds),
                   horizontalAccuracy: 5, speedMetersPerSecond: speed.map { $0 / 3.6 })
    }

    private func motion(_ kind: MotionKind) -> MotionEvidence {
        MotionEvidence(kind: kind, receivedAt: origin)
    }

    @Test func drivingRequiresTwentySecondsAndPreservesConfirmationRoute() throws {
        var detector = try DrivingDetector(settings: DetectionSettings())
        for second in [0.0, 10, 19] {
            #expect(detector.observe(point(second), motion: motion(.automotive),
                                     now: origin.addingTimeInterval(second), isRecording: false) == nil)
        }
        let event = detector.observe(point(20), motion: motion(.automotive),
                                     now: origin.addingTimeInterval(20), isRecording: false)
        guard case let .start(start, route) = event else {
            Issue.record("Jízda nebyla potvrzena"); return
        }
        #expect(start == origin)
        #expect(route.count == 3)
        #expect(route.first?.startsNewSegment == true)
    }

    @Test func speedWithoutAutomotiveEvidenceCannotStart() throws {
        for kind in [MotionKind.other, .stationary, .unknown] {
            var detector = try DrivingDetector(settings: DetectionSettings())
            for second in stride(from: 0.0, through: 60, by: 10) {
                #expect(detector.observe(point(second, speed: 50), motion: motion(kind),
                                         now: origin.addingTimeInterval(second), isRecording: false) == nil)
            }
        }
        var detector = try DrivingDetector(settings: DetectionSettings())
        #expect(detector.observe(point(0), motion: nil, now: origin, isRecording: false) == nil)
    }

    @Test func gpsGapRestartsConfirmation() throws {
        var detector = try DrivingDetector(settings: DetectionSettings())
        for second in [0.0, 10, 100, 110] {
            #expect(detector.observe(point(second), motion: motion(.automotive),
                                     now: origin.addingTimeInterval(second), isRecording: false) == nil)
        }
        guard case let .start(start, _) = detector.observe(point(120), motion: motion(.automotive),
                now: origin.addingTimeInterval(120), isRecording: false) else {
            Issue.record("Chybí potvrzení po obnovení dat"); return
        }
        #expect(start == origin.addingTimeInterval(100))
    }

    @Test func stopRequiresContinuousStationaryEvidenceFor180Seconds() throws {
        var detector = try DrivingDetector(settings: DetectionSettings())
        for second in stride(from: 0.0, to: 180, by: 10) {
            #expect(detector.observe(point(second, speed: 3), motion: motion(.stationary),
                                     now: origin.addingTimeInterval(second), isRecording: true) == nil)
        }
        #expect(detector.observe(point(180, speed: 3), motion: motion(.stationary),
                                 now: origin.addingTimeInterval(180), isRecording: true)
                == .provisionalEnd(at: origin.addingTimeInterval(180)))
    }

    @Test func lowSpeedAloneAndMissingGPSNeverEndTrip() throws {
        var detector = try DrivingDetector(settings: DetectionSettings())
        for second in stride(from: 0.0, through: 200, by: 10) {
            #expect(detector.observe(point(second, speed: 0), motion: motion(.automotive),
                                     now: origin.addingTimeInterval(second), isRecording: true) == nil)
        }
        for second in [210.0, 220, 1000, 1010] {
            #expect(detector.observe(point(second, speed: 0), motion: motion(.stationary),
                                     now: origin.addingTimeInterval(second), isRecording: true) == nil)
        }
    }

    @Test func reminderIsOptionalAndEmittedOnceBeforeEnd() throws {
        var settings = DetectionSettings()
        settings.stopNotificationEnabled = true
        var detector = try DrivingDetector(settings: settings)
        var events: [DrivingEvent] = []
        for second in stride(from: 0.0, through: 180, by: 10) {
            if let event = detector.observe(point(second, speed: 0), motion: motion(.stationary),
                                             now: origin.addingTimeInterval(second), isRecording: true) {
                events.append(event)
            }
        }
        #expect(events == [.stopReminder, .provisionalEnd(at: origin.addingTimeInterval(180))])
    }

    @Test func unusableSampleAndExplicitPauseResetEvidence() throws {
        var detector = try DrivingDetector(settings: DetectionSettings())
        _ = detector.observe(point(0), motion: motion(.automotive), now: origin, isRecording: false)
        _ = detector.observe(point(10, speed: nil), motion: motion(.automotive),
                             now: origin.addingTimeInterval(10), isRecording: false)
        #expect(detector.observe(point(20), motion: motion(.automotive),
                                 now: origin.addingTimeInterval(20), isRecording: false) == nil)
        detector.resetEvidence()
        #expect(detector.observe(point(40), motion: motion(.automotive),
                                 now: origin.addingTimeInterval(40), isRecording: false) == nil)
    }

    @Test func customConfirmationDurationIsUsed() throws {
        var settings = DetectionSettings()
        settings.movementConfirmationSeconds = 10
        var detector = try DrivingDetector(settings: settings)
        _ = detector.observe(point(0), motion: motion(.automotive), now: origin, isRecording: false)
        let event = detector.observe(point(10), motion: motion(.automotive),
                                     now: origin.addingTimeInterval(10), isRecording: false)
        #expect(event != nil)
    }
}
