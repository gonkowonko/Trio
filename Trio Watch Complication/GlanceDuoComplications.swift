import SwiftUI
import WidgetKit

// LOCAL: GLANCE-DUO. Two complications meant to stack on Modular Duo for track cycling
// (8 Dec 2026):
// - "Trio Glance Number": glucose and arrow, as big as the slot allows.
// - "Trio Glance Details": the delta and the reading age, large, side by side.
//
// watchOS draws each complication on its own and can hold one back by a reading while
// the other draws. So Number never relies on Details for its age: it greys itself once
// its own reading is `lateAfter` old (one timeline entry, drawn only if no newer
// reading has replaced the timeline by then). If Details is the one behind, its age
// just reads older than it is.
//
// Same data as Glance, and only that: the watch's own G7 readings saved by
// `GlanceDirectFeed`, which reloads these kinds with Glance's, once per reading. Uses
// Glance's provider, store and colours (GlanceComplication.swift), so they go if Glance
// goes. Sizes come from the slot, so they fill whichever face they're on.
//
// To remove: delete this file, the `GLANCE-DUO` entries in TrioWatchComplication.swift
// and the two kinds in `GlanceDirectFeed.reloadKinds`.

enum GlanceDuo {
    /// Also in `GlanceDirectFeed.reloadKinds`; the strings must match.
    static let numberKind = "TrioGlanceNumberComplication"
    static let detailsKind = "TrioGlanceDetailsComplication"

    /// Readings come every 5 minutes; a number older than this has missed its redraw.
    static let lateAfter: TimeInterval = 6 * 60

    static func model(for entry: GlanceEntry, fullColor: Bool) -> ComplicationModel {
        ComplicationModel(
            kind: .glucose,
            state: entry.state,
            rendering: ComplicationRendering(
                referenceDate: entry.date,
                isPlaceholder: entry.isPlaceholder,
                fullColor: fullColor
            )
        )
    }
}

// MARK: - Number timeline

/// Glance's timeline, plus an entry at `lateAfter` past the reading so Number greys
/// itself if it's still showing that reading then.
struct GlanceNumberProvider: TimelineProvider {
    private let glance = GlanceProvider()

    func placeholder(in context: Context) -> GlanceEntry { glance.placeholder(in: context) }

    func getSnapshot(in context: Context, completion: @escaping (GlanceEntry) -> Void) {
        glance.getSnapshot(in: context, completion: completion)
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<GlanceEntry>) -> Void) {
        glance.getTimeline(in: context) { timeline in
            guard let first = timeline.entries.first, !first.isPlaceholder else {
                completion(timeline)
                return
            }
            let late = first.state.date.addingTimeInterval(GlanceDuo.lateAfter)
            guard late > first.date, !timeline.entries.contains(where: { $0.date == late }) else {
                completion(timeline)
                return
            }
            let added = GlanceEntry(date: late, state: first.state, isPlaceholder: false, sensorIssue: first.sensorIssue)
            let entries = (timeline.entries + [added]).sorted { $0.date < $1.date }
            completion(Timeline(entries: entries, policy: timeline.policy))
        }
    }
}

// MARK: - Number view

struct GlanceNumberEntryView: View {
    @Environment(\.widgetRenderingMode) private var renderingMode

    let entry: GlanceEntry

    var body: some View {
        GlanceNumberContent(
            model: GlanceDuo.model(for: entry, fullColor: renderingMode == .fullColor),
            sensorIssue: entry.sensorIssue && !entry.isPlaceholder
        )
        .widgetAccentable()
        .widgetBackground(backgroundView: Color.clear)
    }
}

struct GlanceNumberContent: View {
    let model: ComplicationModel
    var sensorIssue = false

    /// Font size as a share of the slot's height. Rounded bold digits stand ~0.72 em
    /// tall, so 1.2 makes them ~86% of the slot.
    private static let numberScale: CGFloat = 1.2
    /// The line box is ~1.2 em, mostly empty above the digits. Untrimmed it didn't fit
    /// the slot and the whole number was scaled down to ~half the height (8 Dec). Trim
    /// this share of the font size off the top and bottom, as Glance does.
    private static let lineTrim: CGFloat = 0.18
    /// The arrow against the number, as on Glance (30 against 50).
    private static let arrowScale: CGFloat = 0.6

    private var state: ComplicationState { model.displayedState }

    private var isLate: Bool {
        !model.isPlaceholder && model.referenceDate.timeIntervalSince(state.date) >= GlanceDuo.lateAfter
    }

    private var greyed: Bool { model.isStale || sensorIssue || isLate }

    private var glucoseColor: Color {
        if greyed { return ComplicationModel.staleText }
        guard model.fullColor else { return .primary }
        guard let value = state.glucoseValue, !model.isPlaceholder else { return state.glucoseColor }
        return GlanceColorScale(state: state).color(for: value)
    }

    @ViewBuilder private func mark(size: CGFloat) -> some View {
        if sensorIssue {
            Image(systemName: "exclamationmark.triangle.fill")
                .font(.system(size: size * 0.75, weight: .bold))
                .foregroundStyle(model.fullColor ? GlancePalette.amber : .primary)
        } else if !model.trendArrow.isEmpty {
            let arrows = Array(model.trendArrow)
            let arrowSize = arrows.count == 1 ? size : arrows.count == 2 ? size * 0.7 : size * 0.5
            HStack(spacing: -arrowSize * 0.14) {
                ForEach(arrows.indices, id: \.self) { Text(String(arrows[$0])) }
            }
            .font(.system(size: arrowSize, weight: .bold))
            .foregroundStyle(greyed ? ComplicationModel.staleText : Color.primary.opacity(0.85))
        }
    }

    var body: some View {
        GeometryReader { geometry in
            let numberSize = geometry.size.height * Self.numberScale
            // Number and arrow centred together. Centring the number alone (an invisible
            // arrow on the left to balance it) cost the number a third of its width on
            // the watch (8 Dec); in its own slot, size matters more than symmetry.
            HStack(alignment: .center, spacing: numberSize * 0.06) {
                Text(sensorIssue ? state.glucose : model.glucoseText)
                    .font(.system(size: numberSize, weight: .bold))
                    .foregroundStyle(glucoseColor)
                mark(size: numberSize * Self.arrowScale)
            }
            .lineLimit(1)
            .minimumScaleFactor(0.4)
            .padding(.vertical, -numberSize * Self.lineTrim)
            .frame(width: geometry.size.width, height: geometry.size.height)
        }
        .fontDesign(.rounded)
    }
}

// MARK: - Details view

struct GlanceDetailsEntryView: View {
    @Environment(\.widgetRenderingMode) private var renderingMode

    let entry: GlanceEntry

    var body: some View {
        GlanceDetailsContent(
            model: GlanceDuo.model(for: entry, fullColor: renderingMode == .fullColor),
            sensorIssue: entry.sensorIssue && !entry.isPlaceholder
        )
        .widgetAccentable()
        .widgetBackground(backgroundView: Color.clear)
    }
}

struct GlanceDetailsContent: View {
    let model: ComplicationModel
    var sensorIssue = false

    // Secondary information: the delta and minutes at one modest size, so the glucose
    // above stays the thing you see (8 Dec). A big delta (sized from the height) was
    // tried and stood out nearly as much as the glucose.
    /// Sizes as shares of the ~62 pt height, capped: the delta a step above the minutes
    /// (8 Dec; at one size, 22 each, the minutes read as loud as the delta).
    private static let deltaScale: CGFloat = 0.42
    private static let deltaMaxSize: CGFloat = 26
    private static let ageScale: CGFloat = 0.29
    private static let ageMaxSize: CGFloat = 18
    /// Extra space between the delta and the minutes; the slot has ~12 pt spare (8 Dec).
    private static let lineGap: CGFloat = 3
    /// Keeps text off the slot's edges ("0 minutes" touched the left one, 8 Dec).
    private static let inset: CGFloat = 4
    /// The live age claims the whole row unless boxed. At 13 pt "2 minutes" was cut off
    /// in 56 pt and fitted in 68 (8 Dec): ~5.2 em; one more digit makes 5.4. Stale hides
    /// the delta, so "100 minutes" gets more.
    private static let ageEmsFresh: CGFloat = 5.4
    private static let ageEmsStale: CGFloat = 6.2
    /// The divider along the top.
    private static let dividerOpacity: Double = 0.28
    private static let dividerWidth: CGFloat = 1

    private var state: ComplicationState { model.displayedState }

    /// True minus, and a hair space after the sign: a thin space looked loose and none
    /// put the minus against the digit (8 Dec).
    private var deltaText: String {
        let delta = state.delta
        if delta.hasPrefix("-") { return "\u{2212}\u{200A}" + delta.dropFirst() }
        if delta.hasPrefix("+") { return "+\u{200A}" + delta.dropFirst() }
        return delta
    }

    @ViewBuilder private func ageText(size: CGFloat) -> some View {
        if #available(watchOS 11.0, *), !model.isPlaceholder {
            Text(.currentDate, format: .offset(to: state.date, allowedFields: [.minute], maxFieldCount: 1, sign: .never))
                .multilineTextAlignment(.center)
                .frame(width: size * (model.isStale ? Self.ageEmsStale : Self.ageEmsFresh), alignment: .center)
        } else {
            Text(model.isPlaceholder ? ComplicationState.missingValue : "\(state.minutesAgo(at: model.referenceDate))m ago")
        }
    }

    var body: some View {
        GeometryReader { geometry in
            let deltaSize = min(geometry.size.height * Self.deltaScale, Self.deltaMaxSize)
            let ageSize = min(geometry.size.height * Self.ageScale, Self.ageMaxSize)
            // Delta over minutes, both centred under the centred number (8 Dec). Side by
            // side (minutes left, delta right) didn't line up with anything above.
            VStack(spacing: Self.lineGap) {
                if sensorIssue {
                    Text(String(
                        localized: "Sensor issue",
                        comment: "Glance complication: the CGM sensor is withholding readings"
                    ))
                        .foregroundStyle(model.fullColor ? GlancePalette.amber : .primary)
                        .minimumScaleFactor(0.6)
                } else if !model.isStale {
                    // full white: at 90% it read dimmer than the minutes under it (8 Dec)
                    Text(deltaText)
                        .foregroundStyle(Color.primary)
                }
                // white, not Glance's grey: freshness is what it's there for (8 Dec)
                ageText(size: ageSize)
                    .font(.system(size: ageSize, weight: .semibold))
                    .monospacedDigit()
                    .foregroundStyle(model.isStale && model.fullColor ? GlancePalette.amber : .primary)
            }
            .font(.system(size: deltaSize, weight: .semibold))
            .lineLimit(1)
            .padding(.horizontal, Self.inset)
            .frame(width: geometry.size.width, height: geometry.size.height)
        }
        // Option 1 (8 Dec): a full-width grey hairline along the top, to set Details apart
        // from the Number above it on Modular Duo.
        .overlay(alignment: .top) {
            Rectangle()
                .fill(Color.white.opacity(Self.dividerOpacity))
                .frame(height: Self.dividerWidth)
        }
        .fontDesign(.rounded)
    }
}

// MARK: - Widgets

struct TrioGlanceNumberComplication: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: GlanceDuo.numberKind, provider: GlanceNumberProvider()) { entry in
            GlanceNumberEntryView(entry: entry)
        }
        .configurationDisplayName(String(
            localized: "Trio Glance Number",
            comment: "Name of the glucose-number watch complication"
        ))
        .description(String(
            localized: "Glucose and trend as big as the slot allows, straight from the sensor. Pairs with Trio Glance Details.",
            comment: "Description of the glucose-number watch complication"
        ))
        .supportedFamilies([.accessoryRectangular])
    }
}

struct TrioGlanceDetailsComplication: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: GlanceDuo.detailsKind, provider: GlanceProvider()) { entry in
            GlanceDetailsEntryView(entry: entry)
        }
        .configurationDisplayName(String(
            localized: "Trio Glance Details",
            comment: "Name of the delta and reading-age watch complication"
        ))
        .description(String(
            localized: "Glucose change and reading age, large, straight from the sensor. Pairs with Trio Glance Number.",
            comment: "Description of the delta and reading-age watch complication"
        ))
        .supportedFamilies([.accessoryRectangular])
    }
}
