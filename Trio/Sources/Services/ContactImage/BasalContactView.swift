import LoopKit
import SwiftUI

/// LOCAL: BASAL-CONTACT (30 Nov). The "Basal" contact image style: what the pump is
/// delivering now, on the dark disc with a black gap that Loop Status and IOB/COB use, so
/// the three sit as a set inside the watch's white Contacts ring. It follows the Custom
/// Live Activity's basal tile:
/// - scheduled or loop temp: a drop and the rate in insulin blue;
/// - manual temp: a raised hand and the rate in amber;
/// - suspended: a pause symbol and "Susp." in red;
/// - unknown (no pump, mid-change): "– –" in grey. A rate is never inferred.
/// BASAL-BIG (1 Dec): no caption under the rate. "U/h" and "until 10:12" were too small to
/// read on the watch, and the icon and colour already say what the number is; the manual
/// temp's end time is on the Live Activity and the device lane. The rate is larger
/// instead, sized for "1.50" (rates stay at 4 characters or fewer).
/// Rendered by `ContactPicture` via `ImageRenderer` at `Layout.nativeSize`, like Loop Status.
///
/// To take this out: delete this file, the `.basal` case in `ContactImageLayout`, the
/// basal fields in `ContactImageState`, and the lines marked BASAL-CONTACT in
/// ContactImageManager, ContactPicture, the two settings views and the help view.
struct BasalContactView: View {
    let rateText: String?
    let isManual: Bool
    let isSuspended: Bool

    enum Layout {
        static let nativeSize: CGFloat = 256
        /// BASAL-AS-LOOP (1 Dec): Loop Status's icon-over-value layout, with sizes between
        /// BASAL-BIG (40/80: a bare "0" looked lonely under a small drop) and Loop Status's
        /// own 66/60 (on the watch the solid drop outweighed a single "0" or "0.5").
        static let iconSize: CGFloat = 52
        static let valueSize: CGFloat = 70
        static let spacing: CGFloat = 4
        /// Moves icon and rate up, into the wider part of the circle.
        static let lift: CGFloat = 10
        static let rowWidth: CGFloat = 190
        /// The black band and disc, as Loop Status and IOB/COB.
        static let gap: CGFloat = 16
        static let disc = Color(white: 0.17)
        static let dim = Color(white: 0.6)
        /// As `LoopStatusContactView.Layout.timeNarrowing`.
        static let narrowing: CGFloat = 0.88
    }

    private var tint: Color {
        if isSuspended { return .loopRed }
        if rateText == nil { return Layout.dim }
        return isManual ? .loopYellow : .insulin
    }

    private var symbol: String {
        if isSuspended { return "pause.circle.fill" }
        return isManual ? "hand.raised.fill" : "drop.fill"
    }

    private var value: String {
        if isSuspended { return String(localized: "Susp.", comment: "Basal contact image: pump suspended, short") }
        return rateText ?? "– –"
    }

    var body: some View {
        ZStack {
            Circle()
                .fill(Color.black)
            Circle()
                .fill(Layout.disc)
                .padding(Layout.gap)
            VStack(spacing: Layout.spacing) {
                Image(systemName: symbol)
                    .font(.system(size: Layout.iconSize, weight: .semibold))
                    .foregroundStyle(tint)
                Text(value)
                    .font(.system(size: Layout.valueSize, weight: .bold, design: .rounded))
                    .monospacedDigit()
                    .foregroundStyle(tint)
                    .minimumScaleFactor(0.5)
                    .lineLimit(1)
                    .frame(maxWidth: Layout.rowWidth / Layout.narrowing)
                    .scaleEffect(x: Layout.narrowing, y: 1)
            }
            .offset(y: -Layout.lift)
        }
        .frame(width: Layout.nativeSize, height: Layout.nativeSize)
    }
}

/// LOCAL: BASAL-CONTACT. Fills the basal fields of `ContactImageState` from the pump's own
/// delivery state, the rule the Live Activity's basal tile follows
/// (`LiveActivityManager.currentBasalStatus`): never infer a delivery rate. Kept apart from
/// it on purpose, so either can be removed alone.
enum ContactBasalReader {
    static func fill(
        _ state: inout ContactImageState,
        deliveryState: PumpManagerStatus.BasalDeliveryState?,
        isManualTempBasal: Bool,
        scheduledRate: () -> Decimal?
    ) {
        state.basalRateText = nil
        state.basalIsManual = false
        state.basalSuspended = false

        switch deliveryState {
        case let .active(at):
            guard at != .distantPast else { return }
            state.basalRateText = scheduledRate().map(text)
        case let .tempBasal(dose):
            state.basalRateText = text(Decimal(dose.unitsPerHour))
            state.basalIsManual = isManualTempBasal
        case .suspended:
            state.basalSuspended = true
        case .cancelingTempBasal,
             .initiatingTempBasal,
             .none,
             .pumpInoperable,
             .resuming,
             .suspending:
            return
        }
    }

    /// As the Home basal tag (`.insulin`): exact to the pump step, "0.55", "0.025", "2".
    private static func text(_ rate: Decimal) -> String {
        rate.formatted(.insulin)
    }
}
