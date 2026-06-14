//
//  FinishWorkoutSheet.swift
//  Extrain
//

import SwiftUI

struct FinishWorkoutSheet: View {
    @Environment(\.dismiss) private var dismiss

    var defaultName: String
    var durationSeconds: Int
    var totalVolumeKg: Double
    var completedSets: Int
    var units: Units
    var onFinish: (String, String) async -> Void

    @State private var name: String = ""
    @State private var notes: String = ""
    @State private var isWorking = false

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 20) {
                    HStack(spacing: 12) {
                        summaryTile("Duration", UnitsFormatter.compactDuration(durationSeconds), "clock.fill")
                        summaryTile("Volume", VolumeFormatter.display(totalVolumeKg, units: units), "scalemass.fill")
                        summaryTile("Sets", "\(completedSets)", "checkmark.circle.fill")
                    }

                    VStack(alignment: .leading, spacing: 8) {
                        Text("Workout name").font(.headline).foregroundStyle(ExTrainTheme.textPrimary)
                        NumericField(placeholder: "e.g. Push Day", text: $name, keyboard: .default)
                    }

                    VStack(alignment: .leading, spacing: 8) {
                        Text("Notes").font(.headline).foregroundStyle(ExTrainTheme.textPrimary)
                        TextEditor(text: $notes)
                            .frame(height: 120)
                            .scrollContentBackground(.hidden)
                            .padding(10)
                            .background(ExTrainTheme.surfaceElevated, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
                            .foregroundStyle(ExTrainTheme.textPrimary)
                    }

                    PrimaryButton(title: "Save Workout", systemImage: "checkmark", isLoading: isWorking) {
                        Task {
                            isWorking = true
                            await onFinish(name.trimmingCharacters(in: .whitespaces), notes.trimmingCharacters(in: .whitespaces))
                            isWorking = false
                            dismiss()
                        }
                    }
                }
                .padding(ExTrainTheme.screenPadding)
            }
            .background(ExTrainTheme.background)
            .navigationTitle("Finish")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button("Cancel") { dismiss() }.tint(ExTrainTheme.textSecondary)
                }
            }
            .onAppear { if name.isEmpty { name = defaultName } }
        }
    }

    private func summaryTile(_ title: String, _ value: String, _ icon: String) -> some View {
        VStack(spacing: 6) {
            Image(systemName: icon).foregroundStyle(ExTrainTheme.accent)
            Text(value).font(.headline).foregroundStyle(ExTrainTheme.textPrimary).lineLimit(1).minimumScaleFactor(0.6)
            Text(title.uppercased()).font(.caption2.weight(.semibold)).foregroundStyle(ExTrainTheme.textTertiary)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 14)
        .background(ExTrainTheme.surface, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
    }
}
