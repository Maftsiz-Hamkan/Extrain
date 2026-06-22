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
    @State private var previousVolumes: [UUID: Double] = [:]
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
        let totalVolume = live.sets.reduce(0.0) { $0 + $1.volume }
        let prevVolume = previousVolumes[live.exercise.id]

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
            if totalVolume > 0 {
                Divider().padding(.top, 2)
                HStack(alignment: .center) {
                    VStack(alignment: .leading, spacing: 1) {
                        Text("Total Volume")
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(ExTrainTheme.textTertiary)
                        Text(UnitsFormatter.displayVolume(totalVolume, units: appState.units))
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(ExTrainTheme.textPrimary)
                    }
                    Spacer()
                    if let prev = prevVolume, prev > 0 {
                        VolumeDeltaBadge(currentKg: totalVolume, previousKg: prev, units: appState.units)
                    }
                }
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
        liveExercises = LiveExerciseAssembler.assemble(exercises: exercises, sets: sets, catalog: catalog)
        let exerciseIds = liveExercises.map { $0.exercise.id }
        if !exerciseIds.isEmpty {
            previousVolumes = await appState.workouts.previousVolume(
                forExerciseIds: exerciseIds,
                before: workout.startedAt
            )
        }
        let exerciseIds = liveExercises.map { $0.exercise.id }
        if !exerciseIds.isEmpty {
            previousVolumes = await appState.workouts.previousVolume(
                forExerciseIds: exerciseIds,
                before: workout.startedAt
            )
        }
        isLoading = false
    }
}

private struct VolumeDeltaBadge: View {
    let currentKg: Double
    let previousKg: Double
    let units: Units

    private var delta: Double { currentKg - previousKg }
    private var percentChange: Double { previousKg > 0 ? (delta / previousKg) * 100 : 0 }
    private var isPositive: Bool { delta >= 0 }
    private var color: Color { isPositive ? .green : .red }

    var body: some View {
        let pctText = (isPositive ? "+" : "") + UnitsFormatter.trimmedNumber(percentChange, maxFractionDigits: 1) + "%"
        let absVol = UnitsFormatter.displayVolume(abs(delta), units: units, includeUnit: true)
        let volText = (isPositive ? "+" : "-") + absVol

        VStack(alignment: .trailing, spacing: 1) {
            Text(pctText)
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(color)
            Text(volText)
                .font(.caption.weight(.medium))
                .foregroundStyle(color)
        }
    }
}
