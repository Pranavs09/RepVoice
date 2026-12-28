import SwiftUI

struct ExamPrepView: View {
    let onSelect: (WorkoutPlan) -> Void
    let onSave: (WorkoutPlan, [Exercise], Date, Date) -> Bool
    var history: [WorkoutEntry] = []
    var body: some View {
        List {
            Section("Physical recruitment assessments") {
                NavigationLink {
                    PolicePreparationView(onSelect: onSelect, onSave: onSave, history: history)
                } label: {
                    VStack(alignment: .leading, spacing: 6) {
                        Label("Police fitness preparation", systemImage: "figure.run").font(.headline)
                        Text("\(PoliceAgency.all.count) Canadian agencies · official standards, conditioning plans and practice tracking").font(.caption).foregroundStyle(.secondary)
                    }.padding(.vertical, 6)
                }
            }
            Section { Text("Training guidance only. Confirm requirements with the selected agency before testing.").font(.footnote).foregroundStyle(.secondary) }
        }.navigationTitle("Exam Prep")
    }
}
