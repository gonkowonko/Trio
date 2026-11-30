import LoopKit
import SwiftUI

/// LOCAL: BASAL-CONTACT (30 Nov). The "Basal" contact image style: what the pump is
/// delivering now, on the dark disc with a black gap that Loop Status and IOB/COB use, so
/// the three sit as a set inside the watch's white Contacts ring. It follows the Custom
/// Live Activity's basal tile:
/// - scheduled or loop temp: a drop and the rate in insulin blue, "U/h" under it;
/// - manual temp: a raised hand and the rate in amber, "until 10:12" under it;
/// - suspended: a pause symbol and "Susp." in red;
/// - unknown (no pump, mid-change): "– –" in grey. A rate is never inferred.
/// Rendered by `ContactPicture` via `ImageRenderer` at `Layout.nativeSize`, like Loop Status.
///
/// To take this out: delete this file, the `.basal` case in `ContactImageLayout`, the
/// basal fields in `ContactImageState`, and the lines marked BASAL-CONTACT in
/// ContactImageManager, ContactPicture, the two settings views and the help view.
struct BasalContactView: View {
    let rateText: String?
    let isManual: Bool
    let isSuspended: Bool
    let manualEndsAt: Date?

    enum Layout {
        static let nativeSize: CGFloat = 256
        static let iconSize: CGFloat = 44
        static let valueSize: CGFloat = 78
        static let captionSize: CGFloat = 32
        static let spacing: CGFloat = 2
        static let rowWidth: CGFloat = 176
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

    private var caption: String {
        if isSuspended { return String(localized: "Basal", comment: "Basal contact image caption while the pump is suspended") }
        if isManual, !isSuspended, let manualEndsAt, manualEndsAt > Date() {
            let time = manualEndsAt.formatted(date: .omitted, time: .shortened)
            return String(
                localized: "until \(time)",
                comment: "Basal contact image caption while a manual temp basal runs: the clock time it ends"
            )
        }
        return String(localized: "U/h", comment: "Insulin units per hour, short")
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
                Text(caption)
                    .font(.system(size: Layout.captionSize, weight: .semibold, design: .rounded))
                    .foregroundStyle(isManual && !isSuspended ? Color.loopYellow.opacity(0.8) : Layout.dim)
                    .minimumScaleFactor(0.6)
                    .lineLimit(1)
                    .frame(maxWidth: Layout.rowWidth / Layout.narrowing)
                    .scaleEffect(x: Layout.narrowing, y: 1)
            }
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
        state.basalManualEndsAt = nil

        switch deliveryState {
        case let .active(at):
            guard at != .distantPast else { return }
            state.basalRateText = scheduledRate().map(text)
        case let .tempBasal(dose):
            state.basalRateText = text(Decimal(dose.unitsPerHour))
            state.basalIsManual = isManualTempBasal
            state.basalManualEndsAt = isManualTempBasal ? dose.endDate : nil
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
