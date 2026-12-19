import Foundation
import WidgetKit

// LOCAL: GLANCE-DIRECT. The Glance complication's own pipeline: fed only by the
// watch's own G7 link, one reload request per new reading, for the Glance kind
// alone. Nothing from the phone (loop updates, its readings, background refresh)
// writes to it or reloads it. The phone's settings (units, glucose range, colour
// steps, stale time) are read when a reading is saved, from the watch's copy of
// them, but a settings change never triggers a redraw.
//
// Why (25 Nov 2026): with Glance on the shared snapshot it got ~30 reload requests
// an hour for 12 readings, and on the wrist watchOS deferred redraws for 40 minutes
// at a time, so Glance sat a reading behind. This keeps Glance's requests to the
// minimum, so if it still sticks the limit is watchOS, not us.
//
// To remove it: delete this file, its call in WatchCGMHost (`GlanceDirectFeed`),
// put "TrioGlanceComplication" back in `WatchState.reloadInstalledComplications`,
// and point `GlanceProvider` back at `ComplicationStore.load()`.

@MainActor final class GlanceDirectFeed {
    static let shared = GlanceDirectFeed()

    /// Also in GlanceComplication.swift (`GlanceDirectStore`); the strings must match.
    static let stateKey = "GlanceDirect.state"
    /// GLANCE-SENSOR-ISSUE. Also in GlanceComplication.swift (`GlanceDirectStore`).
    static let sensorIssueKey = "GlanceDirect.sensorIssueSince"
    private static let readingsKey = "GlanceDirect.readings"
    /// Glance and GLANCE-DUO (Number, Details), all on the same data. A kind
    /// that isn't on any face reloads as a no-op.
    private static let reloadKinds = [
        "TrioGlanceComplication",
        "TrioGlanceNumberComplication",
        "TrioGlanceDetailsComplication"
    ]
    /// GLANCE-BACKFILL. Readings come every 5 minutes; further apart than this, one was
    /// missed. The redraw then waits for the backfill, and there is no delta without it.
    private static let missedReadingGap: TimeInterval = 7.5 * 60
    /// The backfill follows the reading within a second, or at the latest when the sensor
    /// hangs up about 3 s later. The app is kept awake for 30 s after that.
    private static let backfillTimeout: TimeInterval = 5
    /// GLANCE-DEDUP. The phone's backfill window (GlucoseStorage.backfillGlucose).
    private static let duplicateWindow: TimeInterval = 3.5 * 60

    private struct Reading: Codable {
        var t: TimeInterval
        var mgdl: Int
        var trend: String?
    }

    private let defaults = ComplicationStore.defaults
    private lazy var readings: [Reading] = defaults?.data(forKey: Self.readingsKey)
        .flatMap { try? JSONDecoder().decode([Reading].self, from: $0) } ?? []
    private var lastReloadedReading: TimeInterval?
    /// GLANCE-BACKFILL. The reading whose redraw is waiting for its backfill.
    private var readingAwaitingBackfill: TimeInterval?

    /// Every batch the G7 link delivers: the reading, and any backfill after it.
    func receive(_ incoming: [BloodGlucose]) {
        guard let defaults else { return }
        for reading in incoming {
            guard let value = reading.glucose ?? reading.sgv else { continue }
            let t = reading.dateString.timeIntervalSince1970
            // GLANCE-DEDUP: the phone's rule (GlucoseStorage.backfillGlucose): no reading within
            // 3.5 min of one already kept. A new sensor's presoak backfill interleaves with the
            // old sensor's readings, and same-minute matching kept both as two lines (19 Dec).
            guard !readings.contains(where: { abs($0.t - t) <= Self.duplicateWindow }) else { continue }
            readings.append(Reading(t: t, mgdl: value, trend: reading.direction?.rawValue))
        }
        readings.sort { $0.t < $1.t }
        let from = Date().addingTimeInterval(-ComplicationState.chartWindow).timeIntervalSince1970
        readings.removeAll { $0.t < from }
        defaults.set(try? JSONEncoder().encode(readings), forKey: Self.readingsKey)

        guard let latest = readings.last else { return }
        do {
            defaults.set(try JSONEncoder().encode(state(latest: latest)), forKey: Self.stateKey)
        } catch {
            WatchLogger.shared.warning(.data, "Glance direct state not saved", error: error)
            return
        }
        // GLANCE-SENSOR-ISSUE: a good reading newer than the fault ends it.
        var issueCleared = false
        if let since = defaults.object(forKey: Self.sensorIssueKey) as? Date, latest.t > since.timeIntervalSince1970 {
            defaults.removeObject(forKey: Self.sensorIssueKey)
            issueCleared = true
            WatchLogger.shared.info(.data, "Glance sensor issue cleared by a new reading")
        }
        guard latest.t != lastReloadedReading || issueCleared else { return }
        // GLANCE-BACKFILL. After missed readings the backfill comes just behind the new one,
        // and WidgetKit ignores a second request a moment after the first. So the one request
        // waits for it; before, the graph kept its hole and the delta spanned the gap until
        // the next reading (4 Dec). Any second batch for this reading ends the wait.
        if missedReading(before: latest), readingAwaitingBackfill != latest.t {
            readingAwaitingBackfill = latest.t
            Task {
                try? await Task.sleep(for: .seconds(Self.backfillTimeout))
                guard readingAwaitingBackfill == latest.t else { return }
                reload(latest)
            }
            return
        }
        reload(latest)
    }

    /// LOCAL: GLANCE-SENSOR-ISSUE. The sensor withheld a reading (temporary sensor issue,
    /// failed, expired; not warm-up). Glance keeps the last good reading, greyed, with a
    /// warning in place of the arrow and "Sensor issue" in place of the delta; its age keeps
    /// counting by itself. One redraw when the fault starts, none while it lasts; the next
    /// good reading clears it (`receive`). Called inside the G7 wake, so no request is left
    /// waiting between readings. To remove: delete this function, its call in WatchCGMHost,
    /// the clearing block in `receive`, and the GLANCE-SENSOR-ISSUE parts of GlanceComplication.swift.
    func sensorIssue() {
        guard let defaults, defaults.object(forKey: Self.sensorIssueKey) == nil else { return }
        defaults.set(Date(), forKey: Self.sensorIssueKey)
        Self.reloadKinds.forEach { WidgetCenter.shared.reloadTimelines(ofKind: $0) }
        WatchLogger.shared.info(.data, "Glance sensor issue shown, reload requested")
    }

    private func missedReading(before latest: Reading) -> Bool {
        guard readings.count >= 2 else { return true }
        return latest.t - readings[readings.count - 2].t > Self.missedReadingGap
    }

    private func reload(_ latest: Reading) {
        readingAwaitingBackfill = nil
        lastReloadedReading = latest.t
        Self.reloadKinds.forEach { WidgetCenter.shared.reloadTimelines(ofKind: $0) }
        let age = Int(Date().timeIntervalSince1970 - latest.t)
        WatchLogger.shared.info(.data, "Glance direct reload requested, reading \(age) s old")
    }

    private func state(latest: Reading) -> ComplicationState {
        let range = WatchState.shared.glucoseRange
        let base = ComplicationStore.load() ?? .placeholder
        var delta = ComplicationState.missingValue
        if readings.count >= 2 {
            let previous = readings[readings.count - 2]
            if latest.t - previous.t <= Self.missedReadingGap {
                // in mg/dL, then converted, as the phone does (DELTA-MGDL)
                let changeMgdl = latest.mgdl - previous.mgdl
                let change = range.isMmol
                    ? NSDecimalNumber(decimal: Decimal(changeMgdl).asMmolL).doubleValue
                    : Double(changeMgdl)
                let formatted = range.isMmol ? String(format: "%.1f", change) : String(format: "%.0f", change)
                delta = change < 0 ? formatted : "+" + formatted
            }
        }
        var state = base
        state.date = Date(timeIntervalSince1970: latest.t)
        state.glucose = Decimal(latest.mgdl).formatted(for: range.isMmol ? .mmolL : .mgdL)
        state.glucoseColorHex = range.color(latest.mgdl).toHexString()
        state.trend = latest.trend ?? ""
        state.delta = delta
        state.iob = ComplicationState.missingValue
        state.cob = ComplicationState.missingValue
        state.lastLoopTime = ComplicationState.missingValue
        state.loopDate = nil
        state.units = range.isMmol ? GlucoseUnits.mmolL.rawValue : GlucoseUnits.mgdL.rawValue
        state.glucoseValue = range.display(latest.mgdl)
        state.history = readings.map { ComplicationPoint(timestamp: $0.t, glucose: range.display($0.mgdl)) }
        return state
    }
}
