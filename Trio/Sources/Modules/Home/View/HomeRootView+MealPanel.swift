import Foundation
import SwiftUI

// MARK: - Alarms control (compact button pinned to the header's top-trailing corner)

extension Home.RootView {
    // Upstream's `updateChartReadout`, kept verbatim and where upstream has it, so its future
    // edits still merge here. Its `mealPanel` / `liveMealPanel` are not: this layout has no
    // IOB / COB row, and the readout shows in the device-lanes slot instead
    // (`deviceLanesOrChartReadout` in HomeRootView+HeaderPills.swift).
    /// Decays the readout instead of dropping it: readings and determinations have holes, and
    /// not the same ones, so each half remembers the last selection that resolved it and the
    /// slot only lets go once nothing has resolved for `ChartSelectionLookup.decay`. Run as
    /// `.task(id: chartSelection)`, so the next scrub step cancels a pending decay and
    /// crossing a hole never reaches the timeout.
    ///
    /// Only `isChartReadoutVisible` is cleared when it does let go; the dates it renders from
    /// stay, so the row keeps its values while fading out.
    ///
    /// `@MainActor` because the continuation after the decay sleep would otherwise resume off
    /// the main actor, writing view state from the wrong one.
    @MainActor func updateChartReadout() async {
        if let selection = chartSelection {
            var resolvedAnything = false

            if ChartSelectionLookup.glucose(at: selection, in: state.glucoseFromPersistence) != nil {
                chartReadoutDate = selection
                resolvedAnything = true
            }

            if ChartSelectionLookup.determination(
                at: selection,
                in: state.enactedAndNonEnactedDeterminations
            ) != nil {
                chartReadoutDeterminationDate = selection
                resolvedAnything = true
            } else if let held = chartReadoutDeterminationDate,
                      abs(held.timeIntervalSince(selection)) > ChartSelectionLookup.determinationHold
            {
                // a hop to a different part of the chart, not a hole: don't carry the values over
                chartReadoutDeterminationDate = nil
            }

            if resolvedAnything {
                isChartReadoutVisible = true
                return
            }
        }

        guard isChartReadoutVisible else { return }
        try? await Task.sleep(for: .seconds(ChartSelectionLookup.decay))
        guard !Task.isCancelled else { return }
        isChartReadoutVisible = false
    }

    /// Global snooze control. Following the convention for a mute/snooze
    /// affordance, it lives in the top-trailing corner as an icon-sized target
    /// rather than in the readout pill column: a bell while armed, expanding to
    /// bell.slash + countdown while alarms are snoozed.
    @ViewBuilder var alarmsButton: some View {
        // timerDate keeps the countdown ticking
        // measure from now, so calculation is not based off stale tick date
        // cf. https://github.com/nightscout/Trio/issues/1381
        let isSnoozed = state.alarmsSnoozeUntil > state.timerDate
        let remainingMinutes = max(Int(ceil(state.alarmsSnoozeUntil.timeIntervalSince(max(state.timerDate, Date())) / 60)), 0)
        let remaining = Duration.seconds(remainingMinutes * 60)

        Button {
            showSnoozeSheet = true
        } label: {
            if isSnoozed {
                // LOCAL: PILL-FLOOR. Laid out like the readout pills (icon slot left, text
                // centred, at least their width) and the idle bell's 34pt height. Compact
                // span ("3h", "2h 59m", "45m"; COMPACT-SPAN) rather than upstream's "180 min".
                // `remainingMinutes` rounds up, so a fresh 3 h snooze reads "3h", not "2h 59m".
                HeaderControlPillLabel(
                    systemImage: "bell.slash.fill",
                    // LOCAL: SNOOZE-GREY. Grey, not amber: amber was too strong and clashed
                    // with the loop status. Roll back: .orange for both colours and the tint.
                    iconColor: .secondary,
                    textColor: .secondary,
                    text: Duration.seconds(remainingMinutes * 60).compactTimeSpan() // COMPACT-SPAN
                )
                // LOCAL: LANE-STYLE, neutral: no wash, a quiet rim like a healthy device lane.
                .headerStatusCapsule(tint: nil)
            } else {
                Image(systemName: "bell.fill")
                    .font(.callout) // LOCAL: same icon size as the header pills
                    .foregroundStyle(.primary)
                    .frame(width: 34, height: 34)
                    .glassCircle(strokeOpacity: 0.18)
            }
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text("Alarms"))
        .accessibilityValue(Text(
            isSnoozed
                ? String(
                    localized: "snoozed, \(remaining.formattedSpokenTimeSpan(.minutes)) remaining",
                    comment: "Accessibility: alarm snooze; %@ is a duration like \"15 minutes\". Word it so %@ stays unchanged."
                )
                : String(localized: "active", comment: "Accessibility: alarms active")
        ))
        .accessibilityHint(Text(String(localized: "Opens snooze options", comment: "Accessibility hint")))
        .accessibilityAddTraits(.isButton)
    }
}
