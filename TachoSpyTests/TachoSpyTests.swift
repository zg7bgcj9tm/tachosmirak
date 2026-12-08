import Foundation
import Testing
@testable import TachoSpy

struct TachoSpyTests {
    private func temporaryDirectory() -> URL {
        FileManager.default.temporaryDirectory
            .appendingPathComponent("TachoSpyTests-\(UUID().uuidString)", isDirectory: true)
    }

    @Test func defaultSettingsMatchProductRequirements() throws {
        let settings = DetectionSettings()
        try settings.validate()
        #expect(settings.drivingSpeedKmh == 20)
        #expect(settings.movementConfirmationSeconds == 20)
        #expect(settings.stoppedSpeedKmh == 3)
        #expect(!settings.stopNotificationEnabled)
        #expect(settings.stopNotificationSeconds == 60)
        #expect(settings.provisionalEndSeconds == 180)
        #expect(settings.mergeWindowSeconds == 900)
    }

    @Test func invalidSettingsAreRejected() {
        var settings = DetectionSettings()
        settings.drivingSpeedKmh = 3
        #expect(throws: DetectionSettingsError.invalidSpeed) { try settings.validate() }
        settings = DetectionSettings()
        settings.stoppedSpeedKmh = -1
        #expect(throws: DetectionSettingsError.invalidSpeed) { try settings.validate() }
        settings = DetectionSettings()
        settings.movementConfirmationSeconds = .nan
        #expect(throws: DetectionSettingsError.invalidDuration) { try settings.validate() }
        settings = DetectionSettings()
        settings.mergeWindowSeconds = 0
        #expect(throws: DetectionSettingsError.invalidDuration) { try settings.validate() }
        settings = DetectionSettings()
        settings.stopNotificationSeconds = settings.provisionalEndSeconds
        #expect(throws: DetectionSettingsError.invalidTimingOrder) { try settings.validate() }
    }

    @Test func tripDatesAndDuration() throws {
        let start = Date(timeIntervalSince1970: 1_000)
        let active = Trip(startedAt: start)
        #expect(active.duration == nil)
        try active.validate()
        let completed = Trip(startedAt: start, endedAt: start.addingTimeInterval(120))
        #expect(completed.duration == 120)
        try completed.validate()
        let invalid = Trip(startedAt: start, endedAt: start.addingTimeInterval(-1))
        #expect(throws: TripValidationError.endBeforeStart) { try invalid.validate() }
    }

    @Test func missingArchiveLoadsDefaultsWithoutWriting() async throws {
        let directory = temporaryDirectory()
        let store = try LocalTripStore(directory: directory)
        #expect(try await store.load() == TripArchive())
        #expect(!FileManager.default.fileExists(atPath: directory.path))
    }

    @Test func tripsAndCustomSettingsSurviveNewStoreInstance() async throws {
        let directory = temporaryDirectory()
        defer { try? FileManager.default.removeItem(at: directory) }
        let store = try LocalTripStore(directory: directory)
        let trip = Trip(startedAt: Date(timeIntervalSince1970: 1_000))
        var settings = DetectionSettings()
        settings.drivingSpeedKmh = 25
        settings.movementConfirmationSeconds = 30
        settings.stoppedSpeedKmh = 2
        settings.stopNotificationEnabled = true
        settings.stopNotificationSeconds = 90
        settings.provisionalEndSeconds = 240
        settings.mergeWindowSeconds = 1_200
        try await store.saveTrip(trip)
        try await store.saveSettings(settings)
        let reopened = try LocalTripStore(directory: directory)
        let archive = try await reopened.load()
        #expect(archive.trips == [trip])
        #expect(archive.settings == settings)
        let values = try directory.resourceValues(forKeys: [.isExcludedFromBackupKey])
        #expect(values.isExcludedFromBackup == true)
    }

    @Test func updatingAndDeletingTripPreservesOtherData() async throws {
        let directory = temporaryDirectory()
        defer { try? FileManager.default.removeItem(at: directory) }
        let store = try LocalTripStore(directory: directory)
        var first = Trip(startedAt: Date(timeIntervalSince1970: 1_000))
        let second = Trip(startedAt: Date(timeIntervalSince1970: 2_000))
        try await store.saveTrip(first)
        try await store.saveTrip(second)
        first.endedAt = first.startedAt.addingTimeInterval(100)
        try await store.saveTrip(first)
        #expect(try await store.load().trips == [first, second])
        try await store.deleteTrip(id: first.id)
        #expect(try await store.load().trips == [second])
        #expect(try await store.load().settings == DetectionSettings())
    }

    @Test func invalidChangesLeaveExistingFileUntouched() async throws {
        let directory = temporaryDirectory()
        defer { try? FileManager.default.removeItem(at: directory) }
        let store = try LocalTripStore(directory: directory)
        let trip = Trip(startedAt: Date(timeIntervalSince1970: 1_000))
        try await store.saveTrip(trip)
        let url = directory.appendingPathComponent("archive.json")
        let before = try Data(contentsOf: url)
        var invalid = DetectionSettings()
        invalid.drivingSpeedKmh = .infinity
        await #expect(throws: DetectionSettingsError.invalidSpeed) {
            try await store.saveSettings(invalid)
        }
        let badTrip = Trip(startedAt: trip.startedAt, endedAt: trip.startedAt.addingTimeInterval(-1))
        await #expect(throws: TripValidationError.endBeforeStart) {
            try await store.saveTrip(badTrip)
        }
        #expect(try Data(contentsOf: url) == before)
    }

    @Test func corruptedArchiveIsNotOverwritten() async throws {
        let directory = temporaryDirectory()
        defer { try? FileManager.default.removeItem(at: directory) }
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        let url = directory.appendingPathComponent("archive.json")
        let corrupt = Data("invalid JSON".utf8)
        try corrupt.write(to: url)
        let store = try LocalTripStore(directory: directory)
        await #expect(throws: DecodingError.self) { try await store.load() }
        await #expect(throws: DecodingError.self) {
            try await store.saveSettings(DetectionSettings())
        }
        #expect(try Data(contentsOf: url) == corrupt)
    }

    @Test func futureSchemaIsNotOverwritten() async throws {
        let directory = temporaryDirectory()
        defer { try? FileManager.default.removeItem(at: directory) }
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        var future = TripArchive()
        future.schemaVersion = 4
        let original = try JSONEncoder().encode(future)
        let url = directory.appendingPathComponent("archive.json")
        try original.write(to: url)
        let store = try LocalTripStore(directory: directory)
        await #expect(throws: LocalTripStoreError.unsupportedSchema(4)) {
            try await store.saveTrip(Trip(startedAt: .now))
        }
        #expect(try Data(contentsOf: url) == original)
    }

    @Test func invalidDecodedArchiveIsRejected() async throws {
        let directory = temporaryDirectory()
        defer { try? FileManager.default.removeItem(at: directory) }
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        let trip = Trip(startedAt: Date(timeIntervalSince1970: 1_000))
        var archive = TripArchive()
        archive.trips = [trip, trip]
        let url = directory.appendingPathComponent("archive.json")
        try JSONEncoder().encode(archive).write(to: url)
        let store = try LocalTripStore(directory: directory)
        await #expect(throws: LocalTripStoreError.duplicateTripID) { try await store.load() }
        archive.trips = []
        archive.settings.drivingSpeedKmh = -10
        try JSONEncoder().encode(archive).write(to: url)
        await #expect(throws: DetectionSettingsError.invalidSpeed) { try await store.load() }
    }

    @Test func concurrentSavesDoNotLoseTrips() async throws {
        let directory = temporaryDirectory()
        defer { try? FileManager.default.removeItem(at: directory) }
        let store = try LocalTripStore(directory: directory)
        let trips = (0..<20).map { Trip(startedAt: Date(timeIntervalSince1970: Double($0))) }
        try await withThrowingTaskGroup(of: Void.self) { group in
            for trip in trips {
                group.addTask { try await store.saveTrip(trip) }
            }
            try await group.waitForAll()
        }
        let archive = try await store.load()
        #expect(Set(archive.trips.map(\.id)) == Set(trips.map(\.id)))
    }

    @Test func writeFailureIsReported() async throws {
        let directory = temporaryDirectory()
        defer { try? FileManager.default.removeItem(at: directory) }
        try Data("file instead of directory".utf8).write(to: directory)
        let store = try LocalTripStore(directory: directory)
        await #expect(throws: (any Error).self) {
            try await store.saveSettings(DetectionSettings())
        }
    }
}
