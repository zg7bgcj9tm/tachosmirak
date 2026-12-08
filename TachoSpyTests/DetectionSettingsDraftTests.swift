import Foundation
import Testing
@testable import TachoSpy

struct DetectionSettingsDraftTests {
    @Test func decimalCommaAndMinutesAreConvertedWithoutChangingNotificationChoice() throws {
        var current = DetectionSettings()
        current.stopNotificationEnabled = true
        var draft = DetectionSettingsDraft(settings: current)
        draft.values[.drivingSpeed] = "25,5"
        draft.values[.stoppedSpeed] = "2.5"
        draft.values[.mergeWindow] = "12,5"
        let result = try draft.validatedSettings(preserving: current)
        #expect(result.drivingSpeedKmh == 25.5)
        #expect(result.stoppedSpeedKmh == 2.5)
        #expect(result.mergeWindowSeconds == 750)
        #expect(result.stopNotificationEnabled)
    }

    @Test func malformedAndNonFiniteInputsAreRejected() {
        for input in ["", " ", "12abc", "1,2.3", "-1", "nan", "inf", "1e309", "1 000"] {
            var draft = DetectionSettingsDraft(settings: DetectionSettings())
            draft.values[.drivingSpeed] = input
            #expect(throws: (any Error).self) {
                try draft.validatedSettings(preserving: DetectionSettings())
            }
        }
    }

    @Test func timingAndSpeedRelationshipsAreValidated() {
        for (field, input) in [(DetectionParameter.drivingSpeed, "3"),
                               (.confirmation, "0"), (.notificationDelay, "180"),
                               (.mergeWindow, "3")] {
            var draft = DetectionSettingsDraft(settings: DetectionSettings())
            draft.values[field] = input
            #expect(draft.validationMessage(preserving: DetectionSettings()) != nil)
        }
    }

    @Test func defaultsRestoreThresholdsOnly() throws {
        var current = DetectionSettings()
        current.drivingSpeedKmh = 40
        current.stopNotificationEnabled = true
        let draft = DetectionSettingsDraft(settings: DetectionSettings())
        var expected = DetectionSettings()
        expected.stopNotificationEnabled = true
        #expect(try draft.validatedSettings(preserving: current) == expected)
        #expect(current.drivingSpeedKmh == 40)
    }
}
