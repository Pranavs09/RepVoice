import ActivityKit
import SwiftUI
import WidgetKit

@main struct RepVoiceRestWidget: Widget {
    var body: some WidgetConfiguration {
        ActivityConfiguration(for: RestActivityAttributes.self) { context in
            HStack(spacing: 16) {
                Image(systemName: "timer").font(.title2).accessibilityHidden(true)
                VStack(alignment: .leading) {
                    Text("RepVoice rest").font(.headline)
                    Text("Continue when comfortable").font(.caption)
                }
                Spacer()
                countdown(context.state).font(.title2.monospacedDigit())
            }.padding().activityBackgroundTint(.black).activitySystemActionForegroundColor(.white)
                .foregroundStyle(.white)
        } dynamicIsland: { context in
            DynamicIsland {
                DynamicIslandExpandedRegion(.leading) { Label("RepVoice", systemImage: "timer") }
                DynamicIslandExpandedRegion(.trailing) { countdown(context.state).monospacedDigit() }
                DynamicIslandExpandedRegion(.bottom) { Text("Rest · Continue when comfortable") }
            } compactLeading: { Image(systemName: "timer") }
              compactTrailing: { countdown(context.state).monospacedDigit().frame(maxWidth: 52) }
              minimal: { Image(systemName: "timer") }
        }
    }
    private func countdown(_ state: RestActivityAttributes.ContentState) -> some View {
        Text(timerInterval: state.start...max(state.start, state.deadline), countsDown: true)
            .accessibilityLabel("Rest countdown")
    }
}
