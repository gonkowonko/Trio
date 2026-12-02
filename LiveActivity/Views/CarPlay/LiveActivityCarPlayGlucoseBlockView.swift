import SwiftUI
import WidgetKit

/// CARPLAY-CUSTOM: glucose value and trend arrow, with the delta and reading
/// age beneath, all left-aligned to the value.
///
/// Copied from `LiveActivityCustomGlucoseBlockView` and resized for the tile.
/// The lock-screen block centres its lines in a fixed column; this one hangs
/// them off the value's leading edge.
struct LiveActivityCarPlayGlucoseBlockView: View {
    let glucose: String
    let direction: String?
    let delta: String
    let lastReading: Date?
    let glucoseColor: Color

    /// Width reserved for the self-updating age. It is drawn by the system
    /// after layout and reports no usable width of its own, so it must be
    /// given one: "12 minutes" at 10.5pt medium is about 55pt.
    private static let ageWidth: CGFloat = 64

    /// Measured with CoreText (2 Dec 2026): the 36pt rounded digits carry
    /// 7.0pt of empty line box below their ink and 8.9pt above. Untrimmed,
    /// the value-to-delta gap was 11.2pt against 5.7pt delta-to-age, which
    /// is what looked uneven in the car. Trimming the bottom by 5.5 makes
    /// both gaps 4.7pt; trimming the top by 6.75 leaves the block's ink
    /// as close to the age's 2.1pt below as above, so it still centres
    /// optically. Negative padding: the line box shrinks, the glyphs don't.
    private static let valueBottomTrim: CGFloat = -5.5
    private static let valueTopTrim: CGFloat = -6.75

    /// Same windows as the Custom block (LA-BG-STALENESS).
    private static let readingAgingWindow: TimeInterval = 6 * 60

    private var isFresh: Bool {
        LiveActivityCustomFormat.isReadingFresh(lastReading: lastReading)
    }

    private var isAging: Bool {
        guard let lastReading, isFresh else { return false }
        return Date.now.timeIntervalSince(lastReading) >= Self.readingAgingWindow
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            // Centred, not baseline-aligned, so the arrow sits on the middle
            // of the digits (see the Custom block for the measurements).
            HStack(alignment: .center, spacing: 3) {
                Text(isFresh ? glucose : "– –")
                    .font(.system(size: 36, weight: .bold, design: .rounded))
                    .foregroundStyle(isFresh && !isAging ? glucoseColor : Color.secondary)
                    .minimumScaleFactor(0.5)
                    .lineLimit(1)

                if isFresh, let direction, !direction.isEmpty {
                    Text(direction)
                        .font(.system(size: 21, weight: .bold))
                        .lineLimit(1)
                        .minimumScaleFactor(0.5)
                        .foregroundStyle(isAging ? AnyShapeStyle(.secondary) : AnyShapeStyle(.primary.opacity(0.85)))
                }
            }
            // Trims the 36pt rounded value's empty line box so the gaps
            // between the three lines' ink are equal (about 4.7pt each).
            .padding(.top, Self.valueTopTrim)
            .padding(.bottom, Self.valueBottomTrim)

            let trimmed = delta.trimmingCharacters(in: .whitespaces)
            if isFresh, !trimmed.isEmpty {
                Text(trimmed)
                    .font(.system(size: 13, weight: .medium))
                    .monospacedDigit()
                    .foregroundStyle(isAging ? AnyShapeStyle(.secondary) : AnyShapeStyle(.primary.opacity(0.9)))
                    .lineLimit(1)
            }

            ageText
                .font(.system(size: 10.5, weight: .medium))
                .monospacedDigit()
                .foregroundStyle(.secondary)
                .lineLimit(1)
                .minimumScaleFactor(0.8)
        }
        // No `fixedSize`: the block hugs its text when there's room, and the
        // value and arrow shrink together (down to half) when the tile's
        // `minChartWidth` leaves less than "13.9 ↑↑" needs.
    }

    /// "2 minutes": minute-granular, so it redraws once a minute, not every
    /// second (LA-AGE-MINUTES). There is no shorter "2 min" form.
    @ViewBuilder private var ageText: some View {
        if let lastReading {
            Group {
                if #available(iOS 18.0, *) {
                    Text(
                        .currentDate,
                        format: .offset(to: lastReading, allowedFields: [.hour, .minute], maxFieldCount: 1, sign: .never)
                    )
                } else {
                    Text(lastReading, style: .relative)
                }
            }
            .multilineTextAlignment(.leading)
            .frame(width: Self.ageWidth, alignment: .leading)
        } else {
            Text(verbatim: "--")
        }
    }
}
