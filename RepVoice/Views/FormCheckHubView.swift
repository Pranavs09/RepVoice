import SwiftUI

struct FormCheckHubView: View {
    @State private var movement: FormMovement?
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                Text("Form check").font(.largeTitle.bold())
                Text("Practice a supported movement. Camera estimates are experimental, not proof of safe form.").foregroundStyle(.secondary)
                ForEach(FormMovement.allCases) { item in
                    VStack(alignment: .leading, spacing: 8) {
                        Label(item.rawValue, systemImage: "figure.strengthtraining.traditional").font(.headline)
                        Text("Estimated reps and visible \(item.angleLabel.lowercased()) angle").font(.caption).foregroundStyle(.secondary)
                        Button("Open check") { movement = item }.buttonStyle(SessionButtonStyle())
                            .accessibilityLabel("Open \(item.rawValue) check")
                    }.padding(16).background(AppStyle.card, in: RoundedRectangle(cornerRadius: 18))
                }
                Label("On-device camera analysis. No raw videos are saved.", systemImage: "lock.shield").font(.caption)
                Text("Standalone practice does not log sets. During a workout, you can review an estimate before recording it.").font(.caption).foregroundStyle(.secondary)
            }.padding(20)
        }.background(AppStyle.background.ignoresSafeArea()).navigationTitle("Form").navigationBarTitleDisplayMode(.inline)
        .sheet(item: $movement) { item in SquatFormView(movement: item) }
    }
}
