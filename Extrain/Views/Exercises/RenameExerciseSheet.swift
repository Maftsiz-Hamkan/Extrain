//
//  RenameExerciseSheet.swift
//  Extrain
//

import SwiftUI

struct RenameExerciseSheet: View {
    @Environment(AppState.self) private var appState
    @Environment(\.dismiss) private var dismiss

    let exercise: Exercise
    var onSaved: () async -> Void

    @State private var name: String
    @State private var isWorking = false

    init(exercise: Exercise, initialName: String, onSaved: @escaping () async -> Void) {
        self.exercise = exercise
        self.onSaved = onSaved
        _name = State(initialValue: initialName)
    }

    private var canResetAlias: Bool {
        exercise.isSystem && appState.hasDisplayAlias(for: exercise)
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    VStack(alignment: .leading, spacing: 6) {
                        Text("DISPLAY NAME").font(.caption2.weight(.semibold)).foregroundStyle(ExTrainTheme.textTertiary)
                        NumericField(placeholder: "Exercise name", text: $name, keyboard: .default)
                    }

                    if exercise.isSystem {
                        Text("This only changes how the exercise appears for you. The library name stays \"\(exercise.name)\".")
                            .font(.caption)
                            .foregroundStyle(ExTrainTheme.textSecondary)
                    } else {
                        Text("Renaming updates this custom exercise everywhere — routines, live workouts, and history.")
                            .font(.caption)
                            .foregroundStyle(ExTrainTheme.textSecondary)
                    }

                    PrimaryButton(title: "Save", isLoading: isWorking, isEnabled: !name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty) {
                        Task { await save() }
                    }

                    if canResetAlias {
                        Button("Reset to library name") {
                            Task { await resetAlias() }
                        }
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(ExTrainTheme.textSecondary)
                        .frame(maxWidth: .infinity)
                    }
                }
                .padding(ExTrainTheme.screenPadding)
            }
            .background(ExTrainTheme.background)
            .navigationTitle(exercise.isSystem ? "Rename for Me" : "Rename Exercise")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button("Cancel") { dismiss() }.tint(ExTrainTheme.textSecondary)
                }
            }
        }
    }

    private func save() async {
        isWorking = true
        defer { isWorking = false }
        do {
            _ = try await appState.setExerciseDisplayName(name, for: exercise)
            Haptics.success()
            await onSaved()
            dismiss()
        } catch {
            appState.handle(error)
        }
    }

    private func resetAlias() async {
        isWorking = true
        defer { isWorking = false }
        await appState.clearExerciseDisplayAlias(for: exercise)
        Haptics.success()
        await onSaved()
        dismiss()
    }
}
