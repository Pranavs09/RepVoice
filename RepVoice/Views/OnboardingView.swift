import SwiftUI

struct OnboardingView: View {
    @AppStorage("repvoice.onboarded") private var onboarded = false
    @AppStorage("repvoice.goal") private var goal = "Strength"
    @AppStorage("repvoice.preferredName") private var preferredName = ""
    @State private var draftName = ""
    @State private var draftGoal = FitnessGoal.strength
    var onCancel: (() -> Void)? = nil
    var onFinish: (() -> Void)? = nil
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 24) {
                if let onCancel { RepVoiceBackButton(action: onCancel) }
                Image(systemName: "waveform").font(.largeTitle.bold()).foregroundStyle(AppStyle.lime)
                Text(onCancel == nil ? "Welcome to RepVoice" : "Change your focus").font(.largeTitle.bold())
                Text("Your workouts stay on this device. No account or subscription.").foregroundStyle(.secondary)
                TextField("Preferred name (optional)", text: $draftName).textContentType(.givenName).textFieldStyle(.roundedBorder).autocorrectionDisabled()
                Text("Choose your focus").font(.headline)
                Picker("Your focus", selection: $draftGoal) {
                    ForEach(FitnessGoal.allCases) { Text($0.rawValue).tag($0) }
                }.pickerStyle(.menu)
                Text("Start at a comfortable pace. Stop if you feel pain, dizziness, or unwell. Consult a clinician if unsure.").font(.subheadline).foregroundStyle(.secondary)
                Button(onCancel == nil ? "Get started" : "Save focus") { preferredName = TrainerGuidance.preferredName(draftName); goal = draftGoal.rawValue; onboarded = true; onFinish?() }.buttonStyle(SessionButtonStyle())
            }.padding(24)
        }.background(AppStyle.background.ignoresSafeArea()).preferredColorScheme(.dark)
            .onAppear { draftGoal = FitnessGoal.resolve(goal); draftName = preferredName }
    }
}
