//
//  CreateExerciseView.swift
//  Extrain
//

import SwiftUI

struct CreateExerciseView: View {
    @Environment(AppState.self) private var appState
    @Environment(\.dismiss) private var dismiss
    var editing: Exercise?
    var onCreated: () async -> Void

    @State private var name: String
    @State private var group: MuscleGroup
    @State private var equipment: String
    @State private var instructions: String
    @State private var isWorking = false

    init(editing: Exercise? = nil, onCreated: @escaping () async -> Void) {
        self.editing = editing
        self.onCreated = onCreated
        _name = State(initialValue: editing?.name ?? "")
        _group = State(initialValue: editing?.muscleGroup ?? .chest)
        _equipment = State(initialValue: editing?.equipment ?? "")
        _instructions = State(initialValue: editing?.instructions ?? "")
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    field("Name") { NumericField(placeholder: "Exercise name", text: $name, keyboard: .default) }

                    VStack(alignment: .leading, spacing: 6) {
                        Text("MUSCLE GROUP").font(.caption2.weight(.semibold)).foregroundStyle(ExTrainTheme.textTertiary)
                        ScrollView(.horizontal, showsIndicators: false) {
                            HStack(spacing: 8) {
                                ForEach(MuscleGroup.allCases) { mg in
                                    FilterChip(title: mg.label, isSelected: group == mg) { group = mg }
                                }
                            }
                        }
                    }

                    field("Equipment") { NumericField(placeholder: "e.g. Barbell", text: $equipment, keyboard: .default) }
                    field("Instructions") { NumericField(placeholder: "Optional", text: $instructions, keyboard: .default) }

                    if editing != nil {
                        Text("Changes apply everywhere — routines, live workouts, and past history.")
                            .font(.caption)
                            .foregroundStyle(ExTrainTheme.textSecondary)
                    }

                    PrimaryButton(title: editing == nil ? "Create Exercise" : "Save Changes", isLoading: isWorking, isEnabled: !name.trimmingCharacters(in: .whitespaces).isEmpty) {
                        Task { await create() }
                    }
                }
                .padding(ExTrainTheme.screenPadding)
            }
            .background(ExTrainTheme.background)
            .navigationTitle(editing == nil ? "New Exercise" : "Edit Exercise")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button("Cancel") { dismiss() }.tint(ExTrainTheme.textSecondary)
                }
            }
        }
    }

    private func field<Content: View>(_ title: String, @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(title.uppercased()).font(.caption2.weight(.semibold)).foregroundStyle(ExTrainTheme.textTertiary)
            content()
        }
    }

    private func create() async {
        let trimmed = name.trimmingCharacters(in: .whitespaces)
        guard !trimmed.isEmpty else { return }
        isWorking = true
        defer { isWorking = false }
        do {
            if let editing {
                try await appState.supabase.updateExercise(
                    id: editing.id,
                    name: trimmed,
                    muscleGroup: group,
                    equipment: equipment.isEmpty ? nil : equipment,
                    instructions: instructions.isEmpty ? nil : instructions
                )
            } else {
                _ = try await appState.supabase.createExercise(
                    name: trimmed,
                    muscleGroup: group,
                    equipment: equipment.isEmpty ? nil : equipment,
                    instructions: instructions.isEmpty ? nil : instructions
                )
            }
            Haptics.success()
            await onCreated()
            dismiss()
        } catch { appState.handle(error) }
    }
}
