import SwiftUI

/// LOCAL: IOB-COB-CONTACT (30 Nov). The "IOB/COB" contact image style: IOB in blue over
/// COB in amber, a thin divider between them, and a value of 0 in grey so an empty one
/// steps back. No units (1 Dec, IOB-COB-BIG): the colours say which is which, and the
/// room goes to bigger numbers, sized so the widest real pair, "-0.95" over "200", still
/// fits inside the disc (IOB stays under 9.00; COB can reach 200 g). The look of the
/// watch's "Trio Glance IOB/COB" complication, drawn by the phone, on the dark disc with
/// a black gap that Loop Status uses (LOOP-DISC), so the two sit as a pair inside the
/// watch's white Contacts ring.
/// Chosen from mock-ups (option D) over the Split layout, whose medium-weight numbers
/// were lost in that ring. Rendered by `ContactPicture` via `ImageRenderer` at
/// `Layout.nativeSize` and scaled, like Loop Status.
///
/// To take this out: delete this file, the `.iobCob` case in `ContactImageLayout`, and
/// the lines marked IOB-COB-CONTACT in ContactPicture, the two settings views and the
/// help view.
struct IobCobContactView: View {
    /// As the Split layout shows them (`ContactImageState.iobText`, `cobText`).
    let iobText: String?
    let cobText: String?

    enum Layout {
        static let nativeSize: CGFloat = 256
        /// IOB-COB-BIG: was 65 with units; 84 puts "-0.95" against the disc's edge.
        static let valueSize: CGFloat = 78
        static let rowSpacing: CGFloat = 2
        /// Fixed, about as wide as "-0.95", so it doesn't change with the values.
        static let dividerWidth: CGFloat = 170
        static let dividerHeight: CGFloat = 4
        /// The widest a row may be before it shrinks (only past "-0.95", e.g. "-12.50").
        static let rowWidth: CGFloat = 200
        /// The black band between the disc and the watch's white ring, as Loop Status.
        static let gap: CGFloat = 16
        static let disc = Color(white: 0.17)
        static let dim = Color(white: 0.55)
        /// Narrows SF Pro Rounded towards the watch's SF Compact Rounded, as Loop Status
        /// (`LoopStatusContactView.Layout.timeNarrowing`).
        static let narrowing: CGFloat = 0.88
    }

    var body: some View {
        ZStack {
            Circle()
                .fill(Color.black)
            Circle()
                .fill(Layout.disc)
                .padding(Layout.gap)
            VStack(spacing: Layout.rowSpacing) {
                row(iobText, color: .insulin)
                Rectangle()
                    .fill(Color.white.opacity(0.25))
                    .frame(width: Layout.dividerWidth, height: Layout.dividerHeight)
                row(cobText, color: .loopYellow)
            }
        }
        .frame(width: Layout.nativeSize, height: Layout.nativeSize)
    }

    private func row(_ text: String?, color: Color) -> some View {
        let value = text ?? "– –"
        let isEmpty = text == nil || Double(value.replacingOccurrences(of: ",", with: ".")) == 0
        return Text(value)
            .font(.system(size: Layout.valueSize, weight: .bold, design: .rounded))
            .monospacedDigit()
            .foregroundStyle(isEmpty ? Layout.dim : color)
            .minimumScaleFactor(0.6)
            .lineLimit(1)
            .frame(maxWidth: Layout.rowWidth / Layout.narrowing)
            .scaleEffect(x: Layout.narrowing, y: 1)
    }
}
