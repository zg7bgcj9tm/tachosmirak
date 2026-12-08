import Foundation
import Testing
import UserNotifications
@testable import TachoSpy

struct RouteSummaryTests {
    private func point(_ time: Double, longitude: Double = 17, boundary: Bool = false) -> RoutePoint {
        var point = RoutePoint(latitude: 48, longitude: longitude,
                               timestamp: Date(timeIntervalSince1970: time),
                               horizontalAccuracy: 5, speedMetersPerSecond: nil)
        point.startsNewSegment = boundary
        return point
    }

    @Test func emptyAndSinglePointDoNotClaimDistance() {
        let empty = RouteSummary(points: [])
        #expect(empty.segments.isEmpty && !empty.hasMeasuredDistance)
        let single = RouteSummary(points: [point(0)])
        #expect(single.segments.count == 1)
        #expect(single.distanceMeters == 0 && !single.hasMeasuredDistance)
    }

    @Test func distanceExcludesSegmentBreakAndLongGap() {
        let summary = RouteSummary(points: [
            point(0), point(10, longitude: 17.001),
            point(20, longitude: 18, boundary: true), point(30, longitude: 18.001),
            point(100, longitude: 19)
        ])
        #expect(summary.segments.map { $0.points.count } == [2, 2, 1])
        #expect(summary.distanceMeters > 100 && summary.distanceMeters < 200)
        #expect(summary.hasMeasuredDistance)
    }

    @Test func invalidAndOutOfOrderPointsCannotBridgeRoute() {
        let invalid = RoutePoint(latitude: .nan, longitude: 17, timestamp: Date(timeIntervalSince1970: 20),
                                 horizontalAccuracy: 5, speedMetersPerSecond: nil)
        let summary = RouteSummary(points: [
            point(0), invalid, point(30, longitude: 18), point(25, longitude: 19)
        ])
        #expect(summary.segments.count == 3)
        #expect(summary.distanceMeters == 0)
    }

    @Test @MainActor func stopNotificationIsImmediateSilentAndContainsNoTripData() {
        let request = LocalStopNotificationService.request()
        #expect(request.trigger == nil)
        #expect(request.content.sound == nil)
        #expect(request.content.badge == nil)
        #expect(request.content.userInfo.isEmpty)
        #expect(!request.content.body.isEmpty)
    }
}
