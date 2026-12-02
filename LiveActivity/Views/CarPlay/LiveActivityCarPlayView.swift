import ActivityKit
import SwiftUI
import WidgetKit

/// CARPLAY-CUSTOM: the small-family (CarPlay and Watch Smart Stack) layout
/// shown when the Watch/CarPlay style is set to Custom.
///
/// The Custom lock-screen banner scaled down to a tile:
/// - **Left:** glucose value with the trend arrow centred on it, the delta and
///   the reading age beneath, all left-aligned to the value.
/// - **Right:** three hours of readings with faint hour lines.
/// - **Bottom:** IOB, COB and basal, each led by its icon, no captions.
/// - **Loop:** carried by the tile's tint, only when something needs attention.
///
/// The views are copies, not shared with `Views/Custom`, so a lock-screen
/// change cannot move the car tile. What *is* shared is the loop
/// classification (`LiveActivityCustomView.bannerTint`) and the palette, so the
/// tile and the banner always agree on when the loop is late.
///
/// Rolling back: delete this folder and `LiveActivityRootView`, put
/// `LiveActivityView` back in `LiveActivity.swift`, and drop `.custom` from
/// `LockScreenView.smartStackCases`.
struct LiveActivityCarPlayView: View {
    var context: ActivityViewContext<LiveActivityAttributes>

    private var state: LiveActivityAttributes.ContentState { context.state }
    private var detail: LiveActivityAttributes.ContentAdditionalState { context.state.detailedViewState }
    private var isMgdL: Bool { state.unit == "mg/dL" }

    private var tint: LiveActivityCustomModifiers.Tint? {
        LiveActivityCustomView(context: context).bannerTint
    }

    /// Copied from `LiveActivityCustomView.glucoseColor`.
    private var glucoseColor: Color {
        let hasStaticColorScheme = state.glucoseColorScheme == "staticColor"
        let hardCodedLow = isMgdL ? Decimal(55) : 55.asMmolL
        let hardCodedHigh = isMgdL ? Decimal(220) : 220.asMmolL

        return Color.getDynamicGlucoseColor(
            glucoseValue: Decimal(string: state.bg) ?? 100,
            highGlucoseColorValue: hasStaticColorScheme
                ? (isMgdL ? state.highGlucose : state.highGlucose.asMmolL) : hardCodedHigh,
            lowGlucoseColorValue: hasStaticColorScheme
                ? (isMgdL ? state.lowGlucose : state.lowGlucose.asMmolL) : hardCodedLow,
            targetGlucose: isMgdL ? state.target : state.target.asMmolL,
            glucoseColorScheme: state.glucoseColorScheme
        )
    }

    private var lastReadingDate: Date? {
        detail.chart.map(\.date).max()
    }

    var body: some View {
        Group {
            if state.isInitialState {
                Text("Live Activity Expired. Open Trio to Refresh")
                    .minimumScaleFactor(0.01)
            } else {
                VStack(spacing: 4) {
                    HStack(alignment: .center, spacing: 8) {
                        // Laid out first and hugs its text, so the chart takes
                        // whatever is left — but never less than its minimum.
                        // A wide reading ("13.9 ↑↑") that would push the chart
                        // below that shrinks to fit instead.
                        LiveActivityCarPlayGlucoseBlockView(
                            glucose: state.bg,
                            direction: state.direction,
                            delta: state.change,
                            lastReading: lastReadingDate,
                            glucoseColor: glucoseColor
                        )
                        .layoutPriority(1)

                        LiveActivityCarPlayChartView(
                            chart: detail.chart,
                            isMgdL: isMgdL,
                            low: state.lowGlucose,
                            high: state.highGlucose,
                            target: state.target,
                            glucoseColorScheme: state.glucoseColorScheme
                        )
                        .frame(minWidth: Self.minChartWidth, maxWidth: .infinity, maxHeight: .infinity)
                    }
                    .frame(maxHeight: .infinity)

                    Rectangle()
                        .fill(Color.white.opacity(0.15))
                        .frame(height: 1)

                    LiveActivityCarPlayValuesView(
                        iob: detail.iob,
                        cob: detail.cob,
                        basal: detail.basal
                    )
                }
            }
        }
        .modifier(LiveActivityCarPlayModifiers(
            tint: tint,
            adjustmentBar: LiveActivityCarPlayAdjustmentBarView(detail: detail)
        ))
    }

    /// The least the chart may be squeezed to by a wide reading. In the car
    /// the tile measured about 240pt wide from a photo (2 Dec 2026), leaving
    /// the chart ~130pt beside "6.9 →"; "13.9 ↑↑" is 31pt wider still, which
    /// this floor turns into a slightly smaller number rather than a slimmer
    /// chart. Tune on device.
    private static let minChartWidth: CGFloat = 110
}

/// Tile chrome. Black when healthy; the Custom banner's amber, red or
/// blue-grey, darkened, when the loop needs attention. Draws the adjustment
/// bar down the right edge when one is running.
struct LiveActivityCarPlayModifiers: ViewModifier {
    var tint: LiveActivityCustomModifiers.Tint?
    var adjustmentBar: LiveActivityCarPlayAdjustmentBarView

    /// Black laid over the tint so the colour reads as a wash behind the
    /// numbers rather than a fill. Tune on device.
    static let tintedOverlayOpacity: Double = 0.45

    static let edgePadding: CGFloat = 10

    func body(content: Content) -> some View {
        content
            // The bar sits outside the content, so while it shows the right
            // padding grows by its width: the gap from the content to the bar
            // matches the gap from the left edge to the content, and the chart
            // narrows to pay for it.
            .padding(.leading, Self.edgePadding)
            .padding(.trailing, Self.edgePadding + (adjustmentBar.isShowing ? LiveActivityCarPlayAdjustmentBarView.width : 0))
            .padding(.vertical, 8)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .overlay(alignment: .trailing) {
                if adjustmentBar.isShowing {
                    adjustmentBar
                }
            }
            .foregroundStyle(Color.primary)
            .background(Color.black.opacity(tint == nil ? 1 : Self.tintedOverlayOpacity))
            .activityBackgroundTint(tint == nil ? .black : LiveActivityCustomModifiers.backgroundTint(for: tint))
    }
}
