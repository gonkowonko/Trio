import Foundation
import Testing
@testable import Trio

@Suite("Glucose Snooze Summary Tests (SNOOZE-STRIP)") struct GlucoseSnoozeSummaryTests {
    private let now = Date(timeIntervalSince1970: 1_700_000_000)

    private func alarm(_ type: GlucoseAlertType, snoozedFor minutes: Double?, enabled: Bool = true) -> GlucoseAlert {
        var alarm = GlucoseAlert(type: type)
        alarm.isEnabled = enabled
        alarm.snoozedUntil = minutes.map { now.addingTimeInterval($0 * 60) }
        return alarm
    }

    private func summary(_ alerts: [GlucoseAlert], global: Date = .distantPast) -> GlucoseSnoozeSummary? {
        GlucoseSnoozeSummary(alerts: alerts, globalSnoozeUntil: global, now: now)
    }

    @Test("Nothing to show without a running snooze") func nothingSnoozed() {
        #expect(summary([alarm(.high, snoozedFor: nil), alarm(.low, snoozedFor: -1)]) == nil)
    }

    @Test("A snoozed type is shown with its end") func oneSnoozed() {
        let result = summary([alarm(.high, snoozedFor: 60), alarm(.low, snoozedFor: nil)])
        #expect(result?.types == [.high])
        #expect(result?.firstToEnd.until == now.addingTimeInterval(3600))
    }

    @Test("The global snooze belongs to the bell") func globalSnoozeHides() {
        #expect(summary([alarm(.high, snoozedFor: 60)], global: now.addingTimeInterval(60)) == nil)
    }

    @Test("Disabled alarms are left out") func disabledIgnored() {
        #expect(summary([alarm(.high, snoozedFor: 60, enabled: false)]) == nil)
    }

    @Test("Two types with different ends name the first to end") func twoSnoozed() {
        let result = summary([alarm(.high, snoozedFor: 60), alarm(.low, snoozedFor: 15)])
        #expect(result?.types == [.low, .high])
        #expect(result?.firstToEnd.type == .low)
        #expect(result?.endsTogether == false)
    }
}
