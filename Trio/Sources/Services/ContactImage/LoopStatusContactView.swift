import SwiftUI

/// LOCAL: LOOP-CONTACT. The "Loop Status" contact image style: the time the loop last ran
/// under a phone icon, drawn by the phone, so it changes as soon as the loop finishes.
/// Rendered by `ContactPicture` via `ImageRenderer` at `Layout.nativeSize` and scaled up
/// from there, as the Glucose Bobble is.
///
/// LOOP-DISC (30 Nov): the image is a disc in a deep shade of the loop's colour, with the
/// icon and time in white, inside a black gap. On the watch face the Contacts complication
/// puts a white ring round the photo, and the first design (a coloured phone and white
/// time on black) was lost inside it; a disc matches the ring's weight, so the state reads
/// first. A pale disc with dark text was tried on the watch first: its edge blurred into
/// the white ring and it was the only dark-on-light thing on the face, so it took a moment
/// to read. The black gap gives the disc a crisp edge and the deep shades keep the text
/// light-on-dark like the rest of the face (option D of the mock-ups). The phone is
/// smaller than in the first design so the time sits higher, where the circle is wider.
/// To go back: `git revert` the LOOP-DISC commit.
///
/// The state comes from `LoopFreshness`, the same classifier as the contact image's loop
/// ring and the Home loop pill, so all three change at the same moment. The shades are
/// darker versions of the same hues (`discColor`), dark enough for white text.
struct LoopStatusContactView: View {
    let freshness: LoopFreshness
    /// The last loop time ("07:25"), or nil if the loop has never run.
    let lastLoopText: String?

    enum Layout {
        static let nativeSize: CGFloat = 256
        // The image is shown cropped to a circle (contact photo, watch complication),
        // so the time, the widest piece, sits just below the middle where the circle is
        // widest, under a smaller phone.
        /// LOOP-TIME-BIG (1 Dec): were 76, 52 and a 14 lift; the time was small on the watch
        /// next to the phone. 66 pt and up put "00:00" against the watch ring's sides.
        static let iconSize: CGFloat = 66
        static let timeSize: CGFloat = 60
        static let spacing: CGFloat = 4
        static let contentWidth: CGFloat = 190
        /// Moves the pair up a little, so the time's centre is near the circle's.
        static let lift: CGFloat = 6
        /// The black band between the disc and the watch's white ring.
        static let gap: CGFloat = 18
        /// The watch draws its complications in SF Compact Rounded, which has narrower
        /// digits than the phone's SF Pro Rounded. The phone can't use SF Compact (it is a
        /// hidden system font: asking for it by name gives Times), so the time is narrowed
        /// to roughly its width, to sit with the watch's own numbers (30 Nov mock-ups).
        static let timeNarrowing: CGFloat = 0.88
    }

    /// Deep shades of the loop colours (`LoopGreen`, `LoopYellow`, `LoopRed`,
    /// `ManualTempBasal`, `LoopGray`), so white text reads on all of them.
    private var discColor: Color {
        switch freshness {
        case .fresh: Color(red: 0.13, green: 0.45, blue: 0.27)
        // LOOP-GOLD (1 Dec): was (0.62, 0.40, 0.0), which read as brown on the watch.
        case .aging: Color(red: 0.85, green: 0.58, blue: 0.0)
        case .stale: Color(red: 0.62, green: 0.13, blue: 0.13)
        case .manualTemp: Color(red: 0.05, green: 0.32, blue: 0.60)
        case .never,
             .openLoop: Color(white: 0.35)
        }
    }

    /// The watch complication's choice: a struck-through phone once the loop is overdue.
    private var symbol: String {
        freshness == .stale ? "iphone.slash" : "iphone"
    }

    var body: some View {
        ZStack {
            Circle()
                .fill(Color.black)
            Circle()
                .fill(discColor)
                .padding(Layout.gap)
            VStack(spacing: Layout.spacing) {
                Image(systemName: symbol)
                    .font(.system(size: Layout.iconSize, weight: .semibold))

                Text(lastLoopText ?? "– –")
                    .font(.system(size: Layout.timeSize, weight: .bold, design: .rounded))
                    .monospacedDigit()
                    .minimumScaleFactor(0.5)
                    .lineLimit(1)
                    .scaleEffect(x: Layout.timeNarrowing, y: 1)
            }
            .foregroundStyle(.white)
            .frame(width: Layout.contentWidth)
            .offset(y: -Layout.lift)
        }
        .frame(width: Layout.nativeSize, height: Layout.nativeSize)
    }
}
