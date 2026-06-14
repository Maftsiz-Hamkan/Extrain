//
//  RenameWorkoutSheet.swift
//  Extrain
//

import SwiftUI

struct RenameWorkoutSheet: View {
    @Environment(\.dismiss) private var dismiss

    let initialName: String
    var onSave: (String) async -> Void

    @State private var name: String
    @State private var isWorking = false

    init(initialName: String, onSave: @escaping (String) async -> Void) {
        self.initialName = initialName
        self.onSave = onSave
        _name = State(initialValue: initialName)
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    VStack(alignment: .leading, spacing: 6) {
                        Text("WORKOUT NAME").font(.caption2.weight(.semibold)).foregroundStyle(ExTrainTheme.textTertiary)
                        NumericField(placeholder: "e.g. Push Day", text: $name, keyboard: .default)
                    }

                    Text("This name appears in your history and on the home screen.")
                        .font(.caption)
                        .foregroundStyle(ExTrainTheme.textSecondary)

                    PrimaryButton(
                        title: "Save",
                        isLoading: isWorking,
                        isEnabled: !name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
                    ) {
                        Task { await save() }
                    }
                }
                .padding(ExTrainTheme.screenPadding)
            }
            .background(ExTrainTheme.background)
            .navigationTitle("Rename Workout")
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
        await onSave(name.trimmingCharacters(in: .whitespacesAndNewlines))
        Haptics.success()
        dismiss()
    }
}
