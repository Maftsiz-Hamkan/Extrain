//
//  CreateExerciseView.swift
//  Extrain
//

import SwiftUI

struct CreateExerciseView: View {
    @Environment(AppState.self) private var appState
    @Environment(\.dismiss) private var dismiss
    var onCreated: () async -> Void

    @State private var name = ""
    @State private var group: MuscleGroup = .chest
    @State private var equipment = ""
    @State private var instructions = ""
    @State private var isWorking = false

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

                    PrimaryButton(title: "Create Exercise", isLoading: isWorking, isEnabled: !name.trimmingCharacters(in: .whitespaces).isEmpty) {
                        Task { await create() }
                    }
                }
                .padding(ExTrainTheme.screenPadding)
            }
            .background(ExTrainTheme.background)
            .navigationTitle("New Exercise")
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
            _ = try await appState.supabase.createExercise(
                name: trimmed,
                muscleGroup: group,
                equipment: equipment.isEmpty ? nil : equipment,
                instructions: instructions.isEmpty ? nil : instructions
            )
            Haptics.success()
            await onCreated()
            dismiss()
        } catch { appState.handle(error) }
    }
}
