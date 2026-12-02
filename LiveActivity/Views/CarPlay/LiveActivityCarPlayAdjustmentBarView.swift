import SwiftUI
import WidgetKit

/// CARPLAY-CUSTOM: a bar down the tile's right edge while an override or temp
/// target is running. Purple for an override, green for a temp target, split
/// top and bottom when both run, absent otherwise.
///
/// Replaced the named pill (2 Dec 2026): a name or end time never reliably fit
/// the tile; a bar can't be too long, and it covers nothing.
struct LiveActivityCarPlayAdjustmentBarView: View {
    static let width: CGFloat = 5

    let showsOverride: Bool
    let showsTempTarget: Bool

    init(detail: LiveActivityAttributes.ContentAdditionalState) {
        showsOverride = detail.isOverrideActive
            && Self.isRunning(from: detail.overrideDate, minutes: detail.overrideDuration)
        showsTempTarget = detail.isTempTargetActive
            && Self.isRunning(from: detail.tempTargetDate, minutes: detail.tempTargetDuration)
    }

    var isShowing: Bool { showsOverride || showsTempTarget }

    var body: some View {
        VStack(spacing: 0) {
            // Same colours as the app's adjustment buttons and the Custom chip.
            if showsOverride {
                Rectangle().fill(Color.purple)
            }
            if showsTempTarget {
                Rectangle().fill(LiveActivityCustomPalette.green)
            }
        }
        .frame(width: Self.width)
    }

    /// Zero duration means indefinite, so it runs until a push says otherwise.
    /// Otherwise the bar goes as soon as the end passes, even if that push is
    /// late.
    private static func isRunning(from start: Date, minutes: Decimal) -> Bool {
        guard minutes > 0 else { return true }
        let end = start.addingTimeInterval(TimeInterval(truncating: minutes as NSNumber) * 60)
        return end > Date.now
    }
}
