import Charts
import SwiftUI
import WidgetKit

/// CARPLAY-CUSTOM: three hours of readings over the in-range band.
///
/// Copied from `LiveActivityCustomChartView` with the axis labels removed and
/// faint solid hour lines added, drawn like the watch's Glance complication.
/// Dashes are kept for the low and high limits only, so the two kinds of line
/// never read as one grid.
struct LiveActivityCarPlayChartView: View {
    let chart: [LiveActivityAttributes.ChartItem]
    let isMgdL: Bool
    let low: Decimal
    let high: Decimal
    let target: Decimal
    let glucoseColorScheme: String

    private static let window: TimeInterval = 3 * 60 * 60

    private var windowStart: Date { Date().addingTimeInterval(-Self.window) }

    private var converted: [(date: Date, value: Double, color: Color)] {
        let cutoff = windowStart
        return chart
            .filter { $0.date >= cutoff }
            .map { item in
                let value = isMgdL ? item.value : item.value.asMmolL
                return (item.date, Double(truncating: value as NSNumber), pointColor(for: item.value))
            }
            .sorted { $0.date < $1.date }
    }

    /// Per-reading colour in mg/dL, as `LiveActivityCustomChartView`.
    private func pointColor(for value: Decimal) -> Color {
        let isDynamic = glucoseColorScheme == "dynamicColor"
        return Color.getDynamicGlucoseColor(
            glucoseValue: value,
            highGlucoseColorValue: isDynamic ? 220 : high,
            lowGlucoseColorValue: isDynamic ? 55 : low,
            targetGlucose: target,
            glucoseColorScheme: glucoseColorScheme
        )
    }

    private func scaled(_ value: Decimal) -> Double {
        Double(truncating: (isMgdL ? value : value.asMmolL) as NSNumber)
    }

    private var axisStep: Double { isMgdL ? 20 : 1 }

    private var bounds: (min: Double, max: Double) {
        let values = converted.map(\.value)
        let lowLine = scaled(low)
        let highLine = scaled(high)
        let step = axisStep
        let lower = min(values.min() ?? lowLine, lowLine) - step / 2
        let upper = max(values.max() ?? highLine, highLine) + step / 2
        return (
            max(0, (lower / step).rounded(.down) * step),
            (upper / step).rounded(.up) * step
        )
    }

    /// Every whole hour inside the window. No labels, so no need to drop the
    /// one near the right edge as the lock-screen chart does.
    private var hourMarks: [Date] {
        guard let first = Calendar.current.nextDate(
            after: windowStart,
            matching: DateComponents(minute: 0),
            matchingPolicy: .nextTime
        ) else { return [] }

        var marks: [Date] = []
        var mark = first
        let now = Date()
        while mark < now {
            marks.append(mark)
            mark = mark.addingTimeInterval(3600)
        }
        return marks
    }

    var body: some View {
        Chart {
            RectangleMark(
                xStart: .value("Start", windowStart),
                xEnd: .value("End", Date()),
                yStart: .value("Low", scaled(low)),
                yEnd: .value("High", scaled(high))
            )
            .foregroundStyle(LiveActivityCustomPalette.green.opacity(0.12))

            ForEach(hourMarks, id: \.self) { hour in
                RuleMark(x: .value("Hour", hour))
                    .lineStyle(StrokeStyle(lineWidth: 1))
                    .foregroundStyle(Color.white.opacity(0.20))
            }

            RuleMark(y: .value("Low", scaled(low)))
                .lineStyle(.init(lineWidth: 1, dash: [3, 3]))
                .foregroundStyle(LiveActivityCustomPalette.yellow.opacity(0.7))
            RuleMark(y: .value("High", scaled(high)))
                .lineStyle(.init(lineWidth: 1, dash: [3, 3]))
                .foregroundStyle(Color.white.opacity(0.35))

            ForEach(converted, id: \.date) { point in
                PointMark(
                    x: .value("Time", point.date),
                    y: .value("Glucose", point.value)
                )
                .symbolSize(7)
                .foregroundStyle(point.color)
            }
        }
        .chartYScale(domain: bounds.min ... bounds.max)
        .chartXScale(domain: windowStart ... Date())
        .chartXAxis(.hidden)
        .chartYAxis(.hidden)
        .chartLegend(.hidden)
    }
}
