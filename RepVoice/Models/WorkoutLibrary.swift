import Foundation

enum WorkoutLibrary {
    static let plans: [WorkoutPlan] = [
        WorkoutPlan(title: "Full body", subtitle: "A balanced strength session", duration: 25, icon: "figure.strengthtraining.traditional", exercises: [
            Exercise(name: "Bodyweight squat", prescription: "3 sets · 10 reps"), Exercise(name: "Incline push-up", prescription: "3 sets · 8 reps"), Exercise(name: "Glute bridge", prescription: "3 sets · 12 reps")]),
        WorkoutPlan(title: "Dumbbell strength", subtitle: "A simple full-body gym session with a comfortable load", duration: 30, icon: "dumbbell.fill", exercises: [Exercise(name: "Goblet squat", prescription: "2–3 sets · 8 reps"), Exercise(name: "Dumbbell bench press", prescription: "2–3 sets · 8 reps"), Exercise(name: "One-arm dumbbell row", prescription: "2–3 sets · 8 per side")]),
        WorkoutPlan(title: "Core & mobility", subtitle: "Steady movement and control", duration: 15, icon: "figure.cooldown", exercises: [
            Exercise(name: "Dead bug", prescription: "3 sets · 8 per side"), Exercise(name: "Bird dog", prescription: "3 sets · 8 per side"), Exercise(name: "Gentle stretch", prescription: "5 minutes")]),
        WorkoutPlan(title: "Quick cardio", subtitle: "A short movement break", duration: 12, icon: "figure.run", exercises: [
            Exercise(name: "March in place", prescription: "3 minutes"), Exercise(name: "Step-ups", prescription: "3 sets · 1 minute"), Exercise(name: "Easy walk", prescription: "3 minutes")])
    ]
}

