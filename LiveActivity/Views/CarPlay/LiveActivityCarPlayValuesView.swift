import SwiftUI
import WidgetKit

/// CARPLAY-CUSTOM: IOB, COB and basal on one line, each led by its icon, no
/// captions. Icons and colours are the Custom tiles', so the car and the lock
/// screen mark the same value the same way.
struct LiveActivityCarPlayValuesView: View {
    let iob: Decimal
    let cob: Decimal
    let basal: LiveActivityAttributes.BasalStatus?

    private static let decimals: NumberFormatter = {
        let formatter = NumberFormatter()
        formatter.numberStyle = .decimal
        formatter.maximumFractionDigits = 2
        return formatter
    }()

    private static let basalFormatter: NumberFormatter = {
        let formatter = NumberFormatter()
        formatter.numberStyle = .decimal
        formatter.maximumFractionDigits = 3
        return formatter
    }()

    /// As `LiveActivityCustomTilesView.iobNumber`: rounded first, so -0.004
    /// reads "0", not "-0".
    private func iobNumber(_ value: Decimal) -> String {
        var input = value
        var rounded = Decimal()
        NSDecimalRound(&rounded, &input, 2, .plain)
        return rounded.formatted(.number.precision(.fractionLength(0 ... 2)))
    }

    var body: some View {
        HStack(spacing: 0) {
            cell(
                symbol: "syringe.fill",
                value: iobNumber(iob) + " " + String(localized: "U", comment: "Insulin unit"),
                tint: LiveActivityCustomPalette.insulin
            )

            hairline

            cell(
                symbol: "fork.knife",
                value: (Self.decimals.string(from: cob as NSNumber) ?? "--") + " "
                    + String(localized: "g", comment: "gram of carbs"),
                tint: LiveActivityCustomPalette.carbs
            )

            hairline

            basalCell
        }
    }

    private var hairline: some View {
        Rectangle()
            .fill(Color.white.opacity(0.15))
            .frame(width: 1, height: 13)
    }

    private func cell(symbol: String, value: String, tint: Color) -> some View {
        HStack(spacing: 4) {
            Image(systemName: symbol)
                .font(.system(size: 10, weight: .semibold))
            Text(value)
                .font(.system(size: 12, weight: .semibold))
                .monospacedDigit()
                .lineLimit(1)
                .minimumScaleFactor(0.6)
        }
        .foregroundStyle(tint)
        .frame(maxWidth: .infinity)
    }

    @ViewBuilder private var basalCell: some View {
        if let basal {
            if basal.isSuspended {
                cell(
                    symbol: "pause.circle.fill",
                    value: String(localized: "Suspended", comment: "Pump has suspended insulin delivery"),
                    tint: LiveActivityCustomPalette.red
                )
            } else {
                let rate = basal.rate.map { Self.basalFormatter.string(from: $0 as NSNumber) ?? "--" } ?? "--"
                let isManual = basal.kind == .manualTemp
                cell(
                    symbol: isManual ? "hand.raised.fill" : "drop.fill",
                    value: rate + " " + String(localized: "U/hr", comment: "Insulin units per hour"),
                    tint: isManual ? LiveActivityCustomPalette.yellow : LiveActivityCustomPalette.insulin
                )
            }
        } else {
            cell(symbol: "drop.fill", value: "--", tint: .secondary)
        }
    }
}
