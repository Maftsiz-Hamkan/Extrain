//
//  WorkoutHistoryView.swift
//  Extrain
//
//  Read-only summary of a completed workout.
//

import SwiftUI

struct WorkoutHistoryView: View {
    @Environment(AppState.self) private var appState
    @State private var workout: Workout

    @State private var liveExercises: [LiveExercise] = []
    @State private var isLoading = true
    @State private var showRename = false

    init(workout: Workout) {
        _workout = State(initialValue: workout)
    }

    private var completedSets: Int { liveExercises.flatMap(\.sets).filter(\.completed).count }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                VStack(alignment: .leading, spacing: 4) {
                    Text(workout.displayName)
                        .font(.title.weight(.bold))
                        .foregroundStyle(ExTrainTheme.textPrimary)
                    Text(workout.startedAt.formatted(date: .complete, time: .shortened))
                        .font(.caption)
                        .foregroundStyle(ExTrainTheme.textTertiary)
                }

                HStack(spacing: 12) {
                    tile("Duration", UnitsFormatter.compactDuration(workout.durationSeconds ?? 0), "clock.fill")
                    tile("Volume", VolumeFormatter.display(workout.totalVolume ?? 0, units: appState.units), "scalemass.fill")
                    tile("Sets", "\(completedSets)", "checkmark.circle.fill")
                }

                if let notes = workout.notes, !notes.isEmpty {
                    VStack(alignment: .leading, spacing: 6) {
                        Text("Notes").font(.headline).foregroundStyle(ExTrainTheme.textPrimary)
                        Text(notes).font(.subheadline).foregroundStyle(ExTrainTheme.textSecondary)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .exTrainCard()
                }

                if isLoading {
                    ProgressView().tint(ExTrainTheme.accent).frame(maxWidth: .infinity)
                } else if liveExercises.isEmpty {
                    EmptyStateView(systemImage: "dumbbell", title: "No exercises", message: "This workout has no logged exercises.")
                } else {
                    ForEach(liveExercises) { live in
                        historyCard(live)
                    }
                }
            }
            .padding(.horizontal, ExTrainTheme.screenPadding)
            .padding(.vertical, 16)
        }
        .background(ExTrainTheme.background)
        .navigationTitle("Summary")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button("Rename") { showRename = true }.tint(ExTrainTheme.accent)
            }
        }
        .sheet(isPresented: $showRename) {
            RenameWorkoutSheet(initialName: workoutNameForEditing) { name in
                await saveWorkoutName(name)
            }
            .presentationDetents([.medium])
        }
        .task { await load() }
    }

    private var workoutNameForEditing: String {
        if let name = workout.name?.trimmingCharacters(in: .whitespacesAndNewlines), !name.isEmpty {
            return name
        }
        return Workout.suggestedName(startedAt: workout.startedAt)
    }

    private func saveWorkoutName(_ name: String) async {
        do {
            try await appState.workouts.updateWorkoutName(id: workout.id, name: name)
            if let updated = await appState.workouts.loadWorkout(id: workout.id) {
                workout = updated
            }
        } catch {
            appState.handle(error)
        }
    }

    private func historyCard(_ live: LiveExercise) -> some View {
        let completed = live.sets.filter(\.completed)
        return VStack(alignment: .leading, spacing: 10) {
            Text(appState.displayName(for: live.exercise)).font(.headline).foregroundStyle(ExTrainTheme.textPrimary)
            ForEach(completed.indices, id: \.self) { index in
                let set = completed[index]
                HStack {
                    Text("Set \(index + 1)")
                        .font(.subheadline)
                        .foregroundStyle(ExTrainTheme.textTertiary)
                    if set.setType != .normal {
                        Text(set.setType.label)
                            .font(.caption2.weight(.bold))
                            .foregroundStyle(set.setType.tint)
                    }
                    Spacer()
                    Text("\(UnitsFormatter.displayWeight(set.weight, units: appState.units, includeUnit: false)) × \(set.reps ?? 0)")
                        .font(.subheadline.weight(.medium))
                        .foregroundStyle(ExTrainTheme.textPrimary)
                }
            }
            if completed.isEmpty {
                Text("No completed sets").font(.caption).foregroundStyle(ExTrainTheme.textTertiary)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .exTrainCard()
    }

    private func tile(_ title: String, _ value: String, _ icon: String) -> some View {
        VStack(spacing: 6) {
            Image(systemName: icon).foregroundStyle(ExTrainTheme.accent)
            Text(value).font(.headline).foregroundStyle(ExTrainTheme.textPrimary).lineLimit(1).minimumScaleFactor(0.6)
            Text(title.uppercased()).font(.caption2.weight(.semibold)).foregroundStyle(ExTrainTheme.textTertiary)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 14)
        .background(ExTrainTheme.surface, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
    }

    private func load() async {
        if appState.exerciseCatalog.isEmpty {
            await appState.refreshExerciseCatalog()
        }
        let catalog = Dictionary(uniqueKeysWithValues: appState.exerciseCatalog.map { ($0.id, $0) })
        let exercises = await appState.supabase.fetchWorkoutExercises(workoutId: workout.id)
        let sets = await appState.supabase.fetchSets(workoutExerciseIds: exercises.map(\.id))
        let grouped = Dictionary(grouping: sets, by: \.workoutExerciseId)
        liveExercises = exercises.compactMap { we in
            guard let exercise = catalog[we.exerciseId] else { return nil }
            return LiveExercise(workoutExercise: we, exercise: exercise, sets: (grouped[we.id] ?? []).sorted { $0.setIndex < $1.setIndex })
        }
        isLoading = false
    }
}
