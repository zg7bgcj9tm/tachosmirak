import Foundation
import Testing
@testable import TachoSpy

@MainActor
private final class FakeLocationSource: LocationSource {
    var permission = LocationPermission.authorized
    var onPermissionChange: ((LocationPermission) -> Void)?
    var onPoints: (([RoutePoint]) -> Void)?
    var onUnavailable: (() -> Void)?
    var isRunning = false
    var requestCount = 0
    var supportsBackgroundUpdates = false

    func requestPermission() { requestCount += 1 }
    func start() { isRunning = true }
    func stop() { isRunning = false }

    func changePermission(_ value: LocationPermission) {
        permission = value
        onPermissionChange?(value)
    }
}

@MainActor
private final class FakeMotionSource: MotionSource {
    var permission = MotionPermission.authorized
    var onEvidence: ((MotionEvidence?) -> Void)?
    var onPermissionChange: ((MotionPermission) -> Void)?
    var isRunning = false
    func start() { isRunning = true }
    func stop() { isRunning = false; onEvidence?(nil) }
}

@MainActor
private final class FakeStopNotifications: StopNotificationService {
    var allowed = true
    var failDelivery = false
    var requests = 0
    var sends = 0
    var cancellations = 0
    func requestPermission() async throws -> Bool { requests += 1; return allowed }
    func sendStopReminder() async throws {
        if failDelivery { throw StopNotificationError.notAuthorized }
        sends += 1
    }
    func cancel() { cancellations += 1 }
}

@MainActor
private final class RecordingFixture {
    let directory = FileManager.default.temporaryDirectory
        .appendingPathComponent("RecordingTests-\(UUID().uuidString)", isDirectory: true)
    let source = FakeLocationSource()
    let motion = FakeMotionSource()
    let notifications = FakeStopNotifications()
    let store: LocalTripStore
    var clock = Date(timeIntervalSince1970: 10_000)
    lazy var recorder = RecordingController(
        store: store, source: source, motionSource: motion, notifications: notifications, now: { [unowned self] in self.clock }
    )

    init() throws {
        store = try LocalTripStore(directory: directory)
    }

    deinit {
        try? FileManager.default.removeItem(at: directory)
    }

    func loadAndStart() async {
        recorder.load()
        await recorder.waitForPendingOperations()
        recorder.start()
        await recorder.waitForPendingOperations()
    }

    func point(at date: Date? = nil, accuracy: Double = 5) -> RoutePoint {
        RoutePoint(latitude: 48.15, longitude: 17.11, timestamp: date ?? clock,
                   horizontalAccuracy: accuracy, speedMetersPerSecond: nil)
    }
}

@MainActor
struct RecordingTests {
    @Test func permissionIsRequestedOnlyByUserAndRequiredForStart() async throws {
        let f = try RecordingFixture()
        f.source.changePermission(.notDetermined)
        f.recorder.load()
        await f.recorder.waitForPendingOperations()
        #expect(f.source.requestCount == 0)
        f.recorder.start()
        await f.recorder.waitForPendingOperations()
        #expect(f.recorder.activeTrip == nil)
        f.recorder.requestPermission()
        #expect(f.source.requestCount == 1)
        f.source.changePermission(.denied)
        #expect(!f.recorder.canStart)
        f.source.changePermission(.authorized)
        #expect(f.recorder.canStart)
        #expect(f.recorder.activeTrip == nil)
    }

    @Test func startPointsAndImmediateFinishAreSavedInOrder() async throws {
        let f = try RecordingFixture()
        await f.loadAndStart()
        #expect(f.source.isRunning)
        f.clock = f.clock.addingTimeInterval(10)
        f.source.onPoints?([f.point()])
        f.recorder.finish()
        await f.recorder.waitForPendingOperations()
        let archive = try await f.store.load()
        let trip = try #require(archive.trips.first)
        #expect(trip.route.count == 1)
        #expect(trip.route.first?.startsNewSegment == true)
        #expect(trip.endedAt == f.clock)
        #expect(f.recorder.activeTrip == nil)
        #expect(f.recorder.completedCount == 1)
        #expect(!f.source.isRunning)
        let reopened = try LocalTripStore(directory: f.directory)
        #expect(try await reopened.load() == archive)
    }

    @Test func qualityFilterRejectsBadStaleFutureAndDuplicateSamples() throws {
        let start = Date(timeIntervalSince1970: 1_000)
        let now = start.addingTimeInterval(60)
        let trip = Trip(startedAt: start)
        func point(_ date: Date, accuracy: Double = 5, latitude: Double = 48) -> RoutePoint {
            RoutePoint(latitude: latitude, longitude: 17, timestamp: date,
                       horizontalAccuracy: accuracy, speedMetersPerSecond: nil)
        }
        #expect(!RouteFilter.accepted(point(start), for: trip, now: now))
        #expect(!RouteFilter.accepted(point(now.addingTimeInterval(1)), for: trip, now: now))
        #expect(!RouteFilter.accepted(point(now, accuracy: -1), for: trip, now: now))
        #expect(!RouteFilter.accepted(point(now, accuracy: 101), for: trip, now: now))
        #expect(!RouteFilter.accepted(point(now, latitude: .nan), for: trip, now: now))
        #expect(!RouteFilter.accepted(point(now, latitude: 91), for: trip, now: now))
        #expect(RouteFilter.accepted(point(now), for: trip, now: now))
        let withPoint = Trip(startedAt: start, route: [point(now)])
        #expect(!RouteFilter.accepted(point(now), for: withPoint, now: now))
        #expect(!RouteFilter.accepted(point(now.addingTimeInterval(4)), for: withPoint, now: now.addingTimeInterval(4)))
        #expect(RouteFilter.accepted(point(now.addingTimeInterval(5)), for: withPoint, now: now.addingTimeInterval(5)))
        let full = Trip(startedAt: start, route: Array(repeating: point(now), count: RouteFilter.maximumPoints))
        #expect(!RouteFilter.accepted(point(now.addingTimeInterval(5)), for: full, now: now.addingTimeInterval(5)))
    }

    @Test func gpsLossDoesNotEndTripAndCreatesSegmentBreak() async throws {
        let f = try RecordingFixture()
        await f.loadAndStart()
        let id = f.recorder.activeTrip?.id
        f.source.onPoints?([f.point()])
        await f.recorder.waitForPendingOperations()
        f.source.onUnavailable?()
        #expect(f.recorder.locationUnavailable)
        #expect(f.recorder.activeTrip?.endedAt == nil)
        #expect(f.recorder.wantsRecording)
        f.clock = f.clock.addingTimeInterval(10)
        f.source.onPoints?([f.point()])
        await f.recorder.waitForPendingOperations()
        #expect(f.recorder.activeTrip?.id == id)
        #expect(f.recorder.activeTrip?.route.last?.startsNewSegment == true)
        #expect(!f.recorder.locationUnavailable)
    }

    @Test func backgroundAndRevokedPermissionPauseWithoutEndingTrip() async throws {
        let f = try RecordingFixture()
        await f.loadAndStart()
        f.source.onPoints?([f.point()])
        await f.recorder.waitForPendingOperations()
        f.recorder.setForeground(false)
        #expect(!f.source.isRunning)
        f.clock = f.clock.addingTimeInterval(10)
        f.source.onPoints?([f.point()])
        await f.recorder.waitForPendingOperations()
        #expect(f.recorder.activeTrip?.route.count == 1)
        f.recorder.setForeground(true)
        #expect(f.source.isRunning)
        f.source.changePermission(.denied)
        #expect(!f.source.isRunning)
        #expect(f.recorder.activeTrip?.endedAt == nil)
        f.source.changePermission(.authorized)
        #expect(f.source.isRunning)
        f.source.onPoints?([f.point()])
        await f.recorder.waitForPendingOperations()
        #expect(f.recorder.activeTrip?.route.last?.startsNewSegment == true)
        #expect(f.recorder.activeTrip?.route.count == 2)
    }

    @Test func unfinishedTripIsRecoveredWithoutAutomaticallyRecording() async throws {
        let f = try RecordingFixture()
        await f.loadAndStart()
        f.source.onPoints?([f.point()])
        await f.recorder.waitForPendingOperations()
        let source = FakeLocationSource()
        let recovered = RecordingController(store: f.store, source: source, notifications: FakeStopNotifications(), now: { f.clock })
        recovered.load()
        await recovered.waitForPendingOperations()
        #expect(recovered.activeTrip == f.recorder.activeTrip)
        #expect(!source.isRunning)
        #expect(!recovered.wantsRecording)
        #expect(!recovered.canStart)
        recovered.resume()
        #expect(source.isRunning)
        recovered.finish()
        await recovered.waitForPendingOperations()
        #expect(recovered.completedCount == 1)
    }

    @Test func failedStartDoesNotClaimToRecord() async throws {
        let f = try RecordingFixture()
        f.recorder.load()
        await f.recorder.waitForPendingOperations()
        try Data("blocked directory".utf8).write(to: f.directory)
        f.recorder.start()
        await f.recorder.waitForPendingOperations()
        #expect(f.recorder.activeTrip == nil)
        #expect(!f.source.isRunning)
        #expect(f.recorder.problem != nil)
    }

    @Test func failedWriteRetainsPendingPointsForRetry() async throws {
        let f = try RecordingFixture()
        await f.loadAndStart()
        let url = f.directory.appendingPathComponent("archive.json")
        let original = try Data(contentsOf: url)
        let broken = Data("corrupt".utf8)
        try broken.write(to: url)
        f.source.onPoints?([f.point()])
        await f.recorder.waitForPendingOperations()
        #expect(f.recorder.storageFailed)
        #expect(!f.source.isRunning)
        #expect(f.recorder.activeTrip?.route.count == 1)
        #expect(try Data(contentsOf: url) == broken)
        try original.write(to: url)
        f.recorder.retrySave()
        await f.recorder.waitForPendingOperations()
        #expect(!f.recorder.storageFailed)
        #expect(try await f.store.load().trips.first?.route.count == 1)
        #expect(!f.recorder.wantsRecording)
        f.recorder.finish()
        await f.recorder.waitForPendingOperations()
        #expect(f.recorder.completedCount == 1)
    }

    @Test func oldArchiveMigratesOnlyOnSuccessfulWrite() async throws {
        let f = try RecordingFixture()
        try FileManager.default.createDirectory(at: f.directory, withIntermediateDirectories: true)
        let oldTrip = Trip(startedAt: f.clock)
        var archive = TripArchive()
        archive.trips = [oldTrip]
        let encoded = try JSONEncoder().encode(archive)
        var object = try #require(JSONSerialization.jsonObject(with: encoded) as? [String: Any])
        object["schemaVersion"] = 1
        var trips = try #require(object["trips"] as? [[String: Any]])
        trips[0].removeValue(forKey: "route")
        trips[0].removeValue(forKey: "isProvisionalEnd")
        object["trips"] = trips
        let oldData = try JSONSerialization.data(withJSONObject: object)
        let url = f.directory.appendingPathComponent("archive.json")
        try oldData.write(to: url)
        let loaded = try await f.store.load()
        #expect(loaded.schemaVersion == 3)
        #expect(loaded.trips == [oldTrip])
        #expect(try Data(contentsOf: url) == oldData)
        try await f.store.saveSettings(loaded.settings)
        let stored = try JSONDecoder().decode(TripArchive.self, from: Data(contentsOf: url))
        #expect(stored.schemaVersion == 3)
        #expect(stored.trips == [oldTrip])
    }

    @Test func queuedPointCannotEraseBackgroundSegmentBoundary() async throws {
        let f = try RecordingFixture()
        await f.loadAndStart()
        f.source.onPoints?([f.point()])
        // První bod ještě čeká ve frontě; pozadí musí založit nový úsek i tak.
        f.recorder.setForeground(false)
        f.recorder.setForeground(true)
        await f.recorder.waitForPendingOperations()
        f.clock = f.clock.addingTimeInterval(10)
        f.source.onPoints?([f.point()])
        await f.recorder.waitForPendingOperations()
        let route = try #require(f.recorder.activeTrip?.route)
        #expect(route.count == 2)
        #expect(route.allSatisfy { $0.startsNewSegment })
    }

    @Test func invalidRouteCannotBePersisted() async throws {
        let f = try RecordingFixture()
        let trip = Trip(startedAt: f.clock, endedAt: f.clock,
                        route: [f.point(at: f.clock.addingTimeInterval(1))])
        await #expect(throws: TripValidationError.invalidRoute) {
            try await f.store.saveTrip(trip)
        }
    }
}

@MainActor
struct AutomaticRecordingTests {
    @Test func automaticTripIsPersistedAndProvisionallyEnded() async throws {
        let f = try RecordingFixture()
        f.recorder.load()
        await f.recorder.waitForPendingOperations()
        f.recorder.enableAutomatic()
        #expect(f.motion.isRunning && f.source.isRunning)
        let origin = f.clock
        f.motion.onEvidence?(MotionEvidence(kind: .automotive, receivedAt: origin))
        for second in stride(from: 0.0, through: 20, by: 10) {
            f.clock = origin.addingTimeInterval(second)
            f.source.onPoints?([RoutePoint(latitude: 48, longitude: 17, timestamp: f.clock,
                horizontalAccuracy: 5, speedMetersPerSecond: 10)])
            await f.recorder.waitForPendingOperations()
        }
        #expect(f.recorder.activeTrip?.startedAt == origin)
        #expect(f.recorder.activeTrip?.route.count == 3)
        f.motion.onEvidence?(MotionEvidence(kind: .stationary, receivedAt: f.clock))
        for second in stride(from: 30.0, through: 210, by: 10) {
            f.clock = origin.addingTimeInterval(second)
            f.source.onPoints?([RoutePoint(latitude: 48, longitude: 17, timestamp: f.clock,
                horizontalAccuracy: 5, speedMetersPerSecond: 0)])
            await f.recorder.waitForPendingOperations()
        }
        #expect(f.recorder.activeTrip == nil)
        #expect(f.recorder.completedCount == 1)
        let trip = try #require(try await f.store.load().trips.first)
        #expect(trip.isProvisionalEnd)
        #expect(trip.endedAt == origin.addingTimeInterval(210))
        #expect(f.recorder.automaticEnabled && f.source.isRunning)
    }

    @Test func disabledAutomaticModeCancelsQueuedStart() async throws {
        let f = try RecordingFixture()
        f.recorder.load()
        await f.recorder.waitForPendingOperations()
        f.recorder.enableAutomatic()
        let origin = f.clock
        f.motion.onEvidence?(MotionEvidence(kind: .automotive, receivedAt: origin))
        f.source.onPoints?([RoutePoint(latitude: 48, longitude: 17, timestamp: origin,
            horizontalAccuracy: 5, speedMetersPerSecond: 10)])
        await f.recorder.waitForPendingOperations()
        f.clock = origin.addingTimeInterval(20)
        f.source.onPoints?([RoutePoint(latitude: 48, longitude: 17, timestamp: f.clock,
            horizontalAccuracy: 5, speedMetersPerSecond: 10)])
        f.recorder.disableAutomatic()
        await f.recorder.waitForPendingOperations()
        #expect(f.recorder.activeTrip == nil)
        #expect(try await f.store.load().trips.isEmpty)
        #expect(!f.source.isRunning)
    }

    @Test func unavailableMotionStillAllowsManualRecording() async throws {
        let f = try RecordingFixture()
        f.motion.permission = .unavailable
        f.recorder.load()
        await f.recorder.waitForPendingOperations()
        f.recorder.enableAutomatic()
        #expect(!f.recorder.automaticEnabled)
        f.recorder.start()
        await f.recorder.waitForPendingOperations()
        #expect(f.recorder.activeTrip != nil)
        #expect(f.source.isRunning)
    }
}

@MainActor
struct BackgroundRecordingTests {
    @Test func enabledBackgroundSessionKeepsRecordingAndStopsOnFinish() async throws {
        let f = try RecordingFixture()
        f.source.supportsBackgroundUpdates = true
        await f.loadAndStart()
        f.source.onPoints?([f.point()])
        await f.recorder.waitForPendingOperations()
        f.recorder.setForeground(false)
        #expect(f.source.isRunning)
        f.clock = f.clock.addingTimeInterval(10)
        f.source.onPoints?([f.point()])
        await f.recorder.waitForPendingOperations()
        #expect(f.recorder.activeTrip?.route.count == 2)
        #expect(try await f.store.load().trips.first?.route.count == 2)
        f.recorder.setForeground(true)
        f.recorder.finish()
        await f.recorder.waitForPendingOperations()
        #expect(!f.source.isRunning)
        #expect(f.recorder.completedCount == 1)
    }

    @Test func permissionRecoveryInBackgroundWaitsForForeground() async throws {
        let f = try RecordingFixture()
        f.source.supportsBackgroundUpdates = true
        await f.loadAndStart()
        f.recorder.setForeground(false)
        f.source.changePermission(.denied)
        #expect(!f.source.isRunning)
        #expect(f.recorder.activeTrip?.endedAt == nil)
        f.source.changePermission(.authorized)
        #expect(!f.source.isRunning)
        f.recorder.setForeground(true)
        #expect(f.source.isRunning)
    }

    @Test func backgroundCannotStartUnrequestedSession() async throws {
        let f = try RecordingFixture()
        f.source.supportsBackgroundUpdates = true
        f.recorder.load()
        await f.recorder.waitForPendingOperations()
        f.recorder.setForeground(false)
        f.recorder.start()
        f.recorder.enableAutomatic()
        await f.recorder.waitForPendingOperations()
        #expect(!f.source.isRunning && !f.motion.isRunning)
        #expect(f.recorder.activeTrip == nil)
    }

    @Test func automaticStartAndContinuationWorkInBackgroundWithFreshEvidence() async throws {
        let f = try RecordingFixture()
        f.source.supportsBackgroundUpdates = true
        let origin = f.clock
        var old = Trip(startedAt: origin.addingTimeInterval(-100),
                       endedAt: origin.addingTimeInterval(-10),
                       route: [RoutePoint(latitude: 48, longitude: 17,
                           timestamp: origin.addingTimeInterval(-10),
                           horizontalAccuracy: 5, speedMetersPerSecond: 0)])
        old.isProvisionalEnd = true
        try await f.store.saveTrip(old)
        f.recorder.load()
        await f.recorder.waitForPendingOperations()
        #expect(f.recorder.completedCount == 1)
        f.recorder.enableAutomatic()
        f.recorder.setForeground(false)
        f.motion.onEvidence?(MotionEvidence(kind: .automotive, receivedAt: origin))
        for seconds in stride(from: 0.0, through: 20, by: 10) {
            f.clock = origin.addingTimeInterval(seconds)
            f.source.onPoints?([RoutePoint(latitude: 48, longitude: 17, timestamp: f.clock,
                horizontalAccuracy: 5, speedMetersPerSecond: 10)])
            await f.recorder.waitForPendingOperations()
        }
        #expect(f.recorder.activeTrip?.id == old.id)
        #expect(f.recorder.completedCount == 0)
        #expect(f.recorder.lastCompletedTrip == nil)
        #expect(f.recorder.activeTrip?.route.count == 4)
        #expect(f.recorder.activeTrip?.route[1].startsNewSegment == true)
        f.motion.onEvidence?(MotionEvidence(kind: .stationary, receivedAt: f.clock))
        for seconds in stride(from: 30.0, through: 210, by: 10) {
            f.clock = origin.addingTimeInterval(seconds)
            f.source.onPoints?([RoutePoint(latitude: 48, longitude: 17, timestamp: f.clock,
                horizontalAccuracy: 5, speedMetersPerSecond: 0)])
            await f.recorder.waitForPendingOperations()
        }
        #expect(f.recorder.activeTrip == nil)
        #expect(f.recorder.completedCount == 1)
        #expect(f.recorder.lastCompletedTrip?.id == old.id)
        #expect(try await f.store.load().trips.count == 1)
    }

    @Test func deliveryGapInvalidatesOldMotionBeforeDeciding() async throws {
        let f = try RecordingFixture()
        f.source.supportsBackgroundUpdates = true
        f.recorder.load()
        await f.recorder.waitForPendingOperations()
        f.recorder.enableAutomatic()
        f.recorder.setForeground(false)
        let origin = f.clock
        f.motion.onEvidence?(MotionEvidence(kind: .automotive, receivedAt: origin))
        f.source.onPoints?([RoutePoint(latitude: 48, longitude: 17, timestamp: origin,
            horizontalAccuracy: 5, speedMetersPerSecond: 10)])
        await f.recorder.waitForPendingOperations()
        // Po dlouhé odmlce pokračují GPS body, ale Motion dosud neposlal nový stav.
        for seconds in stride(from: 100.0, through: 140, by: 10) {
            f.clock = origin.addingTimeInterval(seconds)
            f.source.onPoints?([RoutePoint(latitude: 48, longitude: 17, timestamp: f.clock,
                horizontalAccuracy: 5, speedMetersPerSecond: 10)])
            await f.recorder.waitForPendingOperations()
        }
        #expect(f.recorder.activeTrip == nil)
        #expect(try await f.store.load().trips.isEmpty)
    }
}

@MainActor
struct HistoryAndNotificationTests {
    private func emit(_ f: RecordingFixture, at seconds: Double, speed: Double) async {
        f.clock = Date(timeIntervalSince1970: 10_000 + seconds)
        f.source.onPoints?([RoutePoint(latitude: 48, longitude: 17, timestamp: f.clock,
            horizontalAccuracy: 5, speedMetersPerSecond: speed)])
        await f.recorder.waitForPendingOperations()
    }

    private func prepareAutomatic(_ f: RecordingFixture, enabled: Bool, background: Bool) async throws {
        var settings = DetectionSettings()
        settings.stopNotificationEnabled = enabled
        try await f.store.saveSettings(settings)
        f.source.supportsBackgroundUpdates = true
        f.recorder.load()
        await f.recorder.waitForPendingOperations()
        f.recorder.enableAutomatic()
        if background { f.recorder.setForeground(false) }
        f.motion.onEvidence?(MotionEvidence(kind: .automotive, receivedAt: f.clock))
        for second in [0.0, 10, 20] { await emit(f, at: second, speed: 10) }
        f.motion.onEvidence?(MotionEvidence(kind: .stationary, receivedAt: f.clock))
    }

    @Test func permissionOnlyRequestedOnExplicitEnableAndPreferencePersists() async throws {
        let f = try RecordingFixture()
        f.recorder.load()
        await f.recorder.waitForPendingOperations()
        #expect(f.notifications.requests == 0)
        #expect(!f.recorder.settings.stopNotificationEnabled)
        f.recorder.setStopNotificationsEnabled(true)
        await f.recorder.waitForPendingOperations()
        #expect(f.notifications.requests == 1)
        #expect(try await f.store.load().settings.stopNotificationEnabled)
        f.recorder.setStopNotificationsEnabled(false)
        await f.recorder.waitForPendingOperations()
        #expect(f.notifications.requests == 1)
        #expect(!f.recorder.settings.stopNotificationEnabled)
        #expect(try await !f.store.load().settings.stopNotificationEnabled)
    }

    @Test func deniedNotificationsDoNotEnableOrBlockManualRecording() async throws {
        let f = try RecordingFixture()
        f.notifications.allowed = false
        f.recorder.load()
        await f.recorder.waitForPendingOperations()
        f.recorder.setStopNotificationsEnabled(true)
        await f.recorder.waitForPendingOperations()
        #expect(!f.recorder.settings.stopNotificationEnabled)
        #expect(f.recorder.notificationIssue != nil)
        f.recorder.start()
        await f.recorder.waitForPendingOperations()
        #expect(f.recorder.activeTrip != nil && f.source.isRunning)
    }

    @Test func failedSettingsSavePreservesPreference() async throws {
        let f = try RecordingFixture()
        f.recorder.load()
        await f.recorder.waitForPendingOperations()
        try Data("blocked directory".utf8).write(to: f.directory)
        f.recorder.setStopNotificationsEnabled(true)
        await f.recorder.waitForPendingOperations()
        #expect(!f.recorder.settings.stopNotificationEnabled)
        #expect(f.recorder.notificationIssue != nil)
        #expect(!f.recorder.isBusy)
    }

    @Test func observedStopDeliversOnceAndMotionClearsReminder() async throws {
        let f = try RecordingFixture()
        try await prepareAutomatic(f, enabled: true, background: true)
        for seconds in stride(from: 30.0, through: 120, by: 10) {
            await emit(f, at: seconds, speed: 0)
        }
        #expect(f.notifications.sends == 1)
        #expect(f.recorder.stopReminderVisible)
        let cancellations = f.notifications.cancellations
        f.motion.onEvidence?(MotionEvidence(kind: .automotive, receivedAt: f.clock))
        #expect(!f.recorder.stopReminderVisible)
        #expect(f.notifications.cancellations > cancellations)
        #expect(f.recorder.activeTrip?.endedAt == nil)
    }

    @Test func foregroundStopUsesInAppMessageOnly() async throws {
        let f = try RecordingFixture()
        try await prepareAutomatic(f, enabled: true, background: false)
        for seconds in stride(from: 30.0, through: 90, by: 10) {
            await emit(f, at: seconds, speed: 0)
        }
        #expect(f.notifications.sends == 0)
        #expect(f.recorder.stopReminderVisible)
    }

    @Test func disabledPreferenceAndGPSLossDoNotNotify() async throws {
        let f = try RecordingFixture()
        try await prepareAutomatic(f, enabled: false, background: true)
        for seconds in stride(from: 30.0, through: 90, by: 10) {
            await emit(f, at: seconds, speed: 0)
        }
        #expect(f.notifications.sends == 0 && !f.recorder.stopReminderVisible)
        let g = try RecordingFixture()
        try await prepareAutomatic(g, enabled: true, background: true)
        await emit(g, at: 30, speed: 0)
        g.source.onUnavailable?()
        await emit(g, at: 1000, speed: 0)
        #expect(g.notifications.sends == 0)
        #expect(g.recorder.activeTrip?.endedAt == nil)
    }

    @Test func failedNotificationDeliveryDoesNotStopSaving() async throws {
        let f = try RecordingFixture()
        try await prepareAutomatic(f, enabled: true, background: true)
        f.notifications.failDelivery = true
        for seconds in stride(from: 30.0, through: 90, by: 10) {
            await emit(f, at: seconds, speed: 0)
        }
        #expect(f.recorder.notificationIssue != nil)
        #expect(!f.recorder.storageFailed && f.source.isRunning)
        #expect(try await f.store.load().trips.first?.route.last?.timestamp == f.clock)
    }

    @Test func historyContainsAllCompletedTripsNewestFirst() async throws {
        let f = try RecordingFixture()
        let old = Trip(startedAt: f.clock.addingTimeInterval(-100), endedAt: f.clock.addingTimeInterval(-90))
        let newer = Trip(startedAt: f.clock.addingTimeInterval(-50), endedAt: f.clock.addingTimeInterval(-40))
        try await f.store.saveTrip(newer)
        try await f.store.saveTrip(old)
        await f.loadAndStart()
        #expect(f.recorder.completedTrips.map { $0.id } == [newer.id, old.id])
        let active = try #require(f.recorder.activeTrip)
        f.recorder.finish()
        await f.recorder.waitForPendingOperations()
        #expect(f.recorder.completedTrips.map { $0.id } == [active.id, newer.id, old.id])
        #expect(f.recorder.completedCount == 3)
    }
}

@MainActor
struct DetectionSettingsRecordingTests {
    @Test func savesThresholdsAndPreservesTripsAndNotificationChoice() async throws {
        let f = try RecordingFixture()
        let trip = Trip(startedAt: f.clock, endedAt: f.clock.addingTimeInterval(60))
        try await f.store.saveTrip(trip)
        var initial = DetectionSettings()
        initial.stopNotificationEnabled = true
        try await f.store.saveSettings(initial)
        f.recorder.load()
        await f.recorder.waitForPendingOperations()
        var updated = DetectionSettings()
        updated.drivingSpeedKmh = 35
        var saved = false
        f.recorder.saveDetectionSettings(updated) { saved = $0 }
        #expect(f.recorder.isBusy)
        #expect(!f.recorder.canStart)
        await f.recorder.waitForPendingOperations()
        #expect(saved)
        let archive = try await LocalTripStore(directory: f.directory).load()
        #expect(archive.settings.drivingSpeedKmh == 35)
        #expect(archive.settings.stopNotificationEnabled)
        #expect(archive.trips == [trip])
        #expect(f.notifications.requests == 0)
    }

    @Test func settingsAreBlockedDuringManualAutomaticAndBackgroundSessions() async throws {
        let f = try RecordingFixture()
        var updated = DetectionSettings()
        updated.drivingSpeedKmh = 35
        var saved = true
        f.recorder.saveDetectionSettings(updated) { saved = $0 }
        #expect(!saved)
        await f.loadAndStart()
        f.recorder.saveDetectionSettings(updated) { saved = $0 }
        #expect(!saved)
        f.recorder.finish()
        await f.recorder.waitForPendingOperations()
        f.recorder.enableAutomatic()
        f.recorder.saveDetectionSettings(updated) { saved = $0 }
        #expect(!saved)
        f.recorder.disableAutomatic()
        f.recorder.setForeground(false)
        f.recorder.saveDetectionSettings(updated) { saved = $0 }
        #expect(!saved)
        #expect(f.recorder.settings == DetectionSettings())
    }

    @Test func invalidSettingsAndFailedWritesKeepOriginalValues() async throws {
        let f = try RecordingFixture()
        try await f.store.saveSettings(DetectionSettings())
        f.recorder.load()
        await f.recorder.waitForPendingOperations()
        var updated = DetectionSettings()
        updated.provisionalEndSeconds = 20
        var saved = true
        f.recorder.saveDetectionSettings(updated) { saved = $0 }
        #expect(!saved)
        #expect(f.recorder.settingsIssue != nil)
        let file = f.directory.appendingPathComponent("archive.json")
        let original = try Data(contentsOf: file)
        let broken = Data("corrupt".utf8)
        try broken.write(to: file)
        updated = DetectionSettings()
        updated.drivingSpeedKmh = 35
        f.recorder.saveDetectionSettings(updated) { saved = $0 }
        await f.recorder.waitForPendingOperations()
        #expect(!saved)
        #expect(f.recorder.settings == DetectionSettings())
        #expect(try Data(contentsOf: file) == broken)
        #expect(!f.recorder.isBusy)
        try original.write(to: file)
        f.recorder.saveDetectionSettings(updated) { saved = $0 }
        await f.recorder.waitForPendingOperations()
        #expect(saved)
        #expect(f.recorder.settingsIssue == nil)
    }

    @Test func savedThresholdIsUsedByNextAutomaticSession() async throws {
        let f = try RecordingFixture()
        f.recorder.load()
        await f.recorder.waitForPendingOperations()
        var updated = DetectionSettings()
        updated.movementConfirmationSeconds = 10
        f.recorder.saveDetectionSettings(updated) { _ in }
        await f.recorder.waitForPendingOperations()
        f.recorder.enableAutomatic()
        let origin = f.clock
        f.motion.onEvidence?(MotionEvidence(kind: .automotive, receivedAt: origin))
        for second in [0.0, 10.0] {
            f.clock = origin.addingTimeInterval(second)
            f.source.onPoints?([RoutePoint(latitude: 48, longitude: 17, timestamp: f.clock,
                horizontalAccuracy: 5, speedMetersPerSecond: 10)])
            await f.recorder.waitForPendingOperations()
        }
        #expect(f.recorder.activeTrip?.startedAt == origin)
    }
}
