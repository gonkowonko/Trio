import SwiftUI

// MARK: - Snoozed glucose alarms in the bottom strip (SNOOZE-STRIP)

/// SNOOZE-STRIP: a snooze picked on an alarm (notification button, Stop, banner) covers only that
/// glucose alarm type, and the Home bell shows only the "snooze everything" one. This names the
/// snoozed types in the bottom strip, in place of the stats, until the snooze ends.
///
/// Local-only file. To remove: delete it and its tests, and unwrap `.whatsNew` and `.stats` in
/// `multiUsePanel()`.
struct GlucoseSnoozeSummary: Equatable {
    struct Entry: Equatable {
        let type: GlucoseAlertType
        let until: Date
    }

    /// One per snoozed type, in alarm priority order. Never empty.
    let entries: [Entry]

    /// Nil when there is nothing to show: no type is snoozed, or the global snooze is on and the
    /// bell already says so.
    init?(alerts: [GlucoseAlert], globalSnoozeUntil: Date, now: Date) {
        guard globalSnoozeUntil <= now else { return nil }
        let entries = GlucoseAlertType.allCases.compactMap { type -> Entry? in
            let ends = alerts
                .filter { $0.type == type && $0.shouldEvaluate }
                .compactMap(\.snoozedUntil)
                .filter { $0 > now }
            return ends.min().map { Entry(type: type, until: $0) }
        }
        guard !entries.isEmpty else { return nil }
        self.entries = entries
    }

    var types: [GlucoseAlertType] { entries.map(\.type) }

    /// The snooze that runs out first.
    var firstToEnd: Entry { entries.min { $0.until < $1.until } ?? entries[0] }

    /// One "snooze" can stamp several types moments apart, so ends within a minute count as one.
    var endsTogether: Bool {
        entries.allSatisfy { $0.until.timeIntervalSince(firstToEnd.until) < 60 }
    }
}

/// Shows the snoozed glucose alarms, or `fallback` when there are none.
struct GlucoseSnoozeStrip<Fallback: View>: View {
    /// The strip's one colour. Orange, red, purple and green already mean something on Home.
    private let tint = Color.indigo

    let globalSnoozeUntil: Date
    /// Home's 30 s tick; keeps the time left moving and drops the strip when the snooze ends.
    let timerDate: Date
    let onEnd: ([GlucoseAlertType]) -> Void
    @ViewBuilder let fallback: () -> Fallback

    @ObservedObject private var store = GlucoseAlertsStore.shared
    @State private var isConfirmingEnd = false
    /// Fixed at the tap, so the question can't change while it is on screen.
    @State private var typesToEnd: [GlucoseAlertType] = []

    init(
        globalSnoozeUntil: Date,
        timerDate: Date,
        onEnd: @escaping ([GlucoseAlertType]) -> Void,
        @ViewBuilder fallback: @escaping () -> Fallback
    ) {
        self.globalSnoozeUntil = globalSnoozeUntil
        self.timerDate = timerDate
        self.onEnd = onEnd
        self.fallback = fallback
    }

    var body: some View {
        let now = max(timerDate, Date())
        let summary = GlucoseSnoozeSummary(alerts: store.alerts, globalSnoozeUntil: globalSnoozeUntil, now: now)

        // the sheet hangs on the container, so it survives the snooze ending underneath it
        ZStack {
            if let summary {
                strip(summary, now: now)
            } else {
                fallback()
            }
        }
        .glassActionSheet(
            Text("End \(Self.names(typesToEnd)) snooze?"),
            message: Text("The alarm can sound again on the next reading."),
            isPresented: $isConfirmingEnd,
            actions: [
                GlassSheetAction("End Snooze", role: .destructive) { onEnd(typesToEnd) }
            ]
        )
    }

    private func strip(_ summary: GlucoseSnoozeSummary, now: Date) -> some View {
        Button {
            typesToEnd = summary.types
            isConfirmingEnd = true
        } label: {
            HStack(spacing: 12) {
                Image(systemName: "moon.fill")
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(.primary)
                    .frame(width: 30, height: 30)
                    .background(Circle().fill(tint.opacity(0.7)))
                    .accessibilityHidden(true)

                VStack(alignment: .leading, spacing: 1) {
                    Text(title(summary))
                        .font(.subheadline).fontWeight(.semibold)
                        .foregroundStyle(.primary)
                    Text(subtitle(summary, now: now))
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                .lineLimit(1)
                .minimumScaleFactor(0.8)

                Spacer(minLength: 8)

                Image(systemName: "chevron.right")
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(.secondary)
            }
            .padding(.horizontal, 16)
            .frame(height: HomeLayout.statsBannerHeight)
            .glassPanel(tint: tint, tintOpacity: 0.26, strokeOpacity: 0.9, strokeWidth: 1.5)
            .padding(.horizontal, 10)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    private func title(_ summary: GlucoseSnoozeSummary) -> String {
        let names = Self.names(summary.types)
        return summary.types.count == 1
            ? String(localized: "\(names) alarm snoozed")
            : String(localized: "\(names) alarms snoozed")
    }

    private func subtitle(_ summary: GlucoseSnoozeSummary, now: Date) -> String {
        let first = summary.firstToEnd
        let time = first.until.formatted(date: .omitted, time: .shortened)
        guard summary.endsTogether else {
            return String(localized: "\(Self.name(first.type)) ends first, at \(time)")
        }
        // rounded up, like the bell's countdown
        let minutes = Int(ceil(first.until.timeIntervalSince(now) / 60))
        let left = Duration.seconds(minutes * 60).formattedTimeSpan(.largestTwoUnits)
        return String(localized: "Until \(time) \u{00B7} \(left) left")
    }

    /// Shorter than `GlucoseAlertType.displayName`, to fit two on one line.
    private static func name(_ type: GlucoseAlertType) -> String {
        switch type {
        case .urgentLow: return String(localized: "Urgent Low")
        case .low: return String(localized: "Low")
        case .high: return String(localized: "High")
        case .carbsRequired,
             .fallingFast,
             .forecastedLow,
             .risingFast: return type.displayName
        }
    }

    private static func names(_ types: [GlucoseAlertType]) -> String {
        types.map(name).formatted(.list(type: .and))
    }
}

extension Home.RootView {
    func glucoseSnoozeStrip<Fallback: View>(
        @ViewBuilder fallback: @escaping () -> Fallback
    ) -> GlucoseSnoozeStrip<Fallback> {
        GlucoseSnoozeStrip(
            globalSnoozeUntil: state.alarmsSnoozeUntil,
            timerDate: state.timerDate,
            onEnd: endGlucoseSnooze,
            fallback: fallback
        )
    }

    /// Same route a snooze takes, with an end date in the past.
    private func endGlucoseSnooze(_ types: [GlucoseAlertType]) {
        info(.alerts, "Glucose alarm snooze ended from Home for \(types.map(\.rawValue).joined(separator: ", "))")
        let broadcaster = resolver.resolve(Broadcaster.self)
        for type in types {
            broadcaster?.notify(GlucoseSnoozeObserver.self, on: .main) { (observer: GlucoseSnoozeObserver) in
                observer.snoozeGlucoseType(type, until: .distantPast)
            }
        }
    }
}
