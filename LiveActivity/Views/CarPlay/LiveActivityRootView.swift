import ActivityKit
import SwiftUI
import WidgetKit

/// CARPLAY-CUSTOM: picks the lock-screen-slot layout. The small family
/// (CarPlay and Watch Smart Stack) with the Custom style gets our tile;
/// everything else goes to upstream's `LiveActivityView` unchanged.
///
/// Lives here so that `LiveActivity.swift` changes by one name and
/// `LiveActivityView.swift` not at all.
struct LiveActivityRootView: View {
    @Environment(\.isWatchOS) var isWatchOS

    var context: ActivityViewContext<LiveActivityAttributes>

    var body: some View {
        if isWatchOS, context.state.lockScreenStyleWatchOS == .custom {
            LiveActivityCarPlayView(context: context)
        } else {
            LiveActivityView(context: context)
        }
    }
}
