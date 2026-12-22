import SwiftUI
import UIKit

/// LOCAL: GLUCOSE-FILLED-CONTACT (22 Dec). The "Glucose Trend Filled" contact image style:
/// the whole disc in a deep shade of the glucose colour, with a white trend arrow over a
/// white number, inside the black gap Loop Status uses (option B of the mock-ups). Two
/// arrows for a fast change. As the reading ages, disc and text fade like the other glucose
/// contact images (`GlucoseFreshness`); at 20 minutes it is a grey disc with dashes.
/// Rendered by `ContactPicture` via `ImageRenderer` at `Layout.nativeSize`, like Loop Status.
///
/// Its twin, `GlucoseTrendContactView`, is a separate copy on purpose, so either can be
/// removed alone. To take this out: delete this file, the `.glucoseFilled` case in
/// `ContactImageLayout`, and the lines marked GLUCOSE-FILLED-CONTACT in ContactPicture, the
/// two settings views and the help view.
struct GlucoseFilledContactView: View {
    let glucoseText: String?
    let direction: BloodGlucose.Direction?
    /// The app's glucose colour (static or dynamic, as set in Trio).
    let glucoseColor: Color
    let freshness: GlucoseFreshness

    enum Layout {
        static let nativeSize: CGFloat = 256
        static let arrowSize: CGFloat = 56
        static let valueSize: CGFloat = 78
        static let spacing: CGFloat = 4
        /// Moves arrow and number up, so the number sits in the wider part of the circle.
        static let lift: CGFloat = 8
        static let rowWidth: CGFloat = 190
        /// The black band between the disc and the watch's white ring, as Basal.
        static let gap: CGFloat = 16
        static let emptyDisc = Color(white: 0.35)
        /// As `LoopStatusContactView.Layout.timeNarrowing`.
        static let narrowing: CGFloat = 0.88
    }

    private var hasValue: Bool { freshness.showsValue && glucoseText != nil }

    private var value: String { hasValue ? glucoseText ?? "– –" : "– –" }

    /// The glucose colour's hue, darkened so white text reads on it. Red and purple are kept
    /// brighter than the greens: at the same brightness red turns brown (Loop Status's
    /// overdue red is 0.62 too) and purple nearly black.
    private var discColor: Color {
        guard hasValue else { return Layout.emptyDisc }
        var hue: CGFloat = 0
        var saturation: CGFloat = 0
        var brightness: CGFloat = 0
        var alpha: CGFloat = 0
        UIColor(glucoseColor).getHue(&hue, saturation: &saturation, brightness: &brightness, alpha: &alpha)
        // A red can come back as just under 360 degrees.
        let degrees = hue * 360 > 330 ? 0 : hue * 360
        let extra = max(0, 1 - degrees / 40, min(1, (degrees - 180) / 90))
        return Color(hue: degrees / 360, saturation: 0.75, brightness: 0.46 + 0.16 * extra)
    }

    private var opacity: Double { hasValue ? freshness.opacity : 1 }

    /// The arrow's turn from pointing right, and how many to draw (two for a fast change).
    /// Nil when the CGM gives no direction: no arrow is drawn, rather than a flat one.
    private var arrow: (degrees: Double, count: Int)? {
        guard freshness.showsValue, glucoseText != nil else { return nil }
        switch direction {
        case .doubleUp,
             .tripleUp: return (-90, 2)
        case .singleUp: return (-90, 1)
        case .fortyFiveUp: return (-45, 1)
        case .flat: return (0, 1)
        case .fortyFiveDown: return (45, 1)
        case .singleDown: return (90, 1)
        case .doubleDown,
             .tripleDown: return (90, 2)
        // `.some(.none)` is the CGM's own "NONE"; a bare `.none` would mean nil.
        case nil,
             .notComputable,
             .rateOutOfRange,
             .some(.none): return nil
        }
    }

    var body: some View {
        ZStack {
            Circle()
                .fill(Color.black)
            Circle()
                .fill(discColor.opacity(opacity))
                .padding(Layout.gap)
            VStack(spacing: Layout.spacing) {
                if let arrow {
                    HStack(spacing: 0) {
                        ForEach(0 ..< arrow.count, id: \.self) { _ in
                            Image(systemName: "arrow.right")
                                .font(.system(size: Layout.arrowSize, weight: .heavy))
                                .rotationEffect(.degrees(arrow.degrees))
                                .frame(width: Layout.arrowSize * (arrow.count > 1 ? 0.87 : 1), height: Layout.arrowSize)
                        }
                    }
                }
                Text(value)
                    .font(.system(size: Layout.valueSize, weight: .bold, design: .rounded))
                    .monospacedDigit()
                    .minimumScaleFactor(0.5)
                    .lineLimit(1)
                    .frame(maxWidth: Layout.rowWidth / Layout.narrowing)
                    .scaleEffect(x: Layout.narrowing, y: 1)
            }
            .foregroundStyle(Color.white.opacity(opacity))
            .offset(y: arrow == nil ? 0 : -Layout.lift)
        }
        .frame(width: Layout.nativeSize, height: Layout.nativeSize)
    }
}
