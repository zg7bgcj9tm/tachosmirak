import Foundation
import Testing
@testable import TachoSpy

struct TripContinuationTests {
    private let origin = Date(timeIntervalSince1970: 10_000)

    private func point(_ seconds: Double, latitude: Double = 48, accuracy: Double = 5) -> RoutePoint {
        RoutePoint(latitude: latitude, longitude: 17, timestamp: origin.addingTimeInterval(seconds),
                   horizontalAccuracy: accuracy, speedMetersPerSecond: 0)
    }

    private func previous() -> Trip {
        var trip = Trip(startedAt: origin, endedAt: origin.addingTimeInterval(100),
                        route: [point(0), point(100)])
        trip.isProvisionalEnd = true
        return trip
    }

    private func next(_ seconds: Double = 200) -> Trip {
        Trip(startedAt: origin.addingTimeInterval(seconds), route: [point(seconds), point(seconds + 20)])
    }

    @Test func continuationPreservesIdentityAndMarksGap() throws {
        let old = previous()
        let new = next()
        let joined = try #require(TripContinuation.joined(previous: old, next: new, window: 900))
        #expect(joined.id == old.id)
        #expect(joined.startedAt == old.startedAt)
        #expect(joined.endedAt == nil && !joined.isProvisionalEnd)
        #expect(joined.route.count == 4)
        #expect(Array(joined.route.prefix(2)) == old.route)
        #expect(joined.route[2].startsNewSegment)
        try joined.validate()
    }

    @Test func windowIncludesBoundaryButRejectsExpiredAndOverlappingTrips() {
        #expect(TripContinuation.joined(previous: previous(), next: next(1000), window: 900) != nil)
        #expect(TripContinuation.joined(previous: previous(), next: next(1001), window: 900) == nil)
        #expect(TripContinuation.joined(previous: previous(), next: next(100), window: 900) == nil)
        #expect(TripContinuation.joined(previous: previous(), next: next(90), window: 900) == nil)
        #expect(TripContinuation.joined(previous: previous(), next: next(), window: 60) == nil)
    }

    @Test func manualEndAndMissingOrDistantPointsPreventMerge() {
        var old = previous()
        old.isProvisionalEnd = false
        #expect(TripContinuation.joined(previous: old, next: next(), window: 900) == nil)
        old = previous()
        old.route = []
        #expect(TripContinuation.joined(previous: old, next: next(), window: 900) == nil)
        var new = next()
        new.route = [point(200, latitude: 49)]
        #expect(TripContinuation.joined(previous: previous(), next: new, window: 900) == nil)
        new.route = [point(200, accuracy: 101)]
        #expect(TripContinuation.joined(previous: previous(), next: new, window: 900) == nil)
        old = previous()
        old.route = [point(0)]
        #expect(TripContinuation.joined(previous: old, next: next(), window: 900) == nil)
    }

    @Test func joinedRouteCannotExceedPointLimit() {
        var old = previous()
        old.route = Array(repeating: point(0), count: RouteFilter.maximumPoints - 1) + [point(100)]
        #expect(TripContinuation.joined(previous: old, next: next(), window: 900) == nil)
    }

    @Test func storeMergesAtomicallyAndSurvivesReopening() async throws {
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: directory) }
        let store = try LocalTripStore(directory: directory)
        let old = previous()
        try await store.saveTrip(old)
        let archive = try await store.startAutomaticTrip(next(), window: 900)
        #expect(archive.trips.count == 1)
        #expect(archive.trips.first?.id == old.id)
        #expect(archive.trips.first?.route.count == 4)
        let reopened = try LocalTripStore(directory: directory)
        #expect(try await reopened.load() == archive)
        let data = try Data(contentsOf: directory.appendingPathComponent("archive.json"))
        await #expect(throws: LocalTripStoreError.unfinishedTripExists) {
            try await store.startAutomaticTrip(next(300), window: 900)
        }
        #expect(try Data(contentsOf: directory.appendingPathComponent("archive.json")) == data)
    }

    @Test func interveningManualTripPreventsMergingEarlierTrip() async throws {
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: directory) }
        let store = try LocalTripStore(directory: directory)
        let old = previous()
        try await store.saveTrip(old)
        try await store.saveTrip(Trip(startedAt: origin.addingTimeInterval(110),
                                     endedAt: origin.addingTimeInterval(150)))
        let archive = try await store.startAutomaticTrip(next(), window: 900)
        #expect(archive.trips.count == 3)
        #expect(archive.trips.first == old)
    }

    @Test func corruptArchiveIsNotOverwrittenByMerge() async throws {
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: directory) }
        let store = try LocalTripStore(directory: directory)
        try await store.saveTrip(previous())
        let url = directory.appendingPathComponent("archive.json")
        let corrupt = Data("corrupt".utf8)
        try corrupt.write(to: url)
        await #expect(throws: DecodingError.self) {
            try await store.startAutomaticTrip(next(), window: 900)
        }
        #expect(try Data(contentsOf: url) == corrupt)
    }

    @Test @MainActor func builtApplicationDeclaresBackgroundLocation() {
        #if os(iOS)
        #expect((Bundle.main.object(forInfoDictionaryKey: "UIBackgroundModes") as? [String])?.contains("location") == true)
        #expect(CoreLocationSource().supportsBackgroundUpdates)
        #endif
    }
}
