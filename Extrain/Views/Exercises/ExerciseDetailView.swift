//
//  ExerciseDetailView.swift
//  Extrain
//

import SwiftUI

struct ExerciseDetailView: View {
    @Environment(AppState.self) private var appState
    @Environment(\.dismiss) private var dismiss
    @State private var exercise: Exercise

    private enum Tab { case info, history }
    @State private var tab: Tab = .info
    @State private var history: [HistoryEntry] = []
    @State private var progressPoints: [ExerciseProgressCalculator.SessionPoint] = []
    @State private var isLoading = false
    @State private var showRename = false

    init(exercise: Exercise) {
        _exercise = State(initialValue: exercise)
    }

    struct HistoryEntry: Identifiable {
        let id = UUID()
        let date: Date
        let workoutName: String
        let sets: [WorkoutSet]
        var best1RM: Double {
            sets.compactMap { set -> Double? in
                guard let w = set.weight, let r = set.reps, r > 0 else { return nil }
                return UnitsFormatter.estimate1RM(weight: w, reps: r)
            }.max() ?? 0
        }

        var maxWeight: Double {
            sets.compactMap(\.weight).max() ?? 0
        }

        var totalVolume: Double {
            sets.reduce(0.0) { $0 + $1.volume }
        }

        func highlightValue(for metric: ProgressMetric) -> Double {
            switch metric {
            case .estimated1RM: return best1RM
            case .topWeight: return maxWeight
            case .volume: return totalVolume
            }
        }
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    Picker("", selection: $tab) {
                        Text("Info").tag(Tab.info)
                        Text("History").tag(Tab.history)
                    }
                    .pickerStyle(.segmented)

                    if tab == .info { infoTab } else { historyTab }
                }
                .padding(ExTrainTheme.screenPadding)
            }
            .background(ExTrainTheme.background)
            .navigationTitle(appState.displayName(for: exercise))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button(exercise.isSystem ? "Rename" : "Edit") { showRename = true }.tint(ExTrainTheme.accent)
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Done") { dismiss() }.tint(ExTrainTheme.accent)
                }
            }
            .sheet(isPresented: $showRename) {
                if exercise.isSystem {
                    RenameExerciseSheet(
                        exercise: exercise,
                        initialName: appState.displayName(for: exercise)
                    ) {
                        await refreshExercise()
                        await loadHistory()
                    }
                    .environment(appState)
                    .presentationDetents([.medium])
                } else {
                    CreateExerciseView(editing: exercise) {
                        await refreshExercise()
                        await loadHistory()
                    }
                    .environment(appState)
                }
            }
            .task { await loadHistory() }
        }
    }

    private var infoTab: some View {
        VStack(alignment: .leading, spacing: 12) {
            InfoRow(label: "Muscle group", value: exercise.muscleGroup.label)
            Divider().overlay(ExTrainTheme.separator)
            InfoRow(label: "Equipment", value: exercise.equipment ?? "—")
            Divider().overlay(ExTrainTheme.separator)
            InfoRow(label: "Type", value: exercise.isSystem ? "System" : "Custom")
            if exercise.isSystem, appState.hasDisplayAlias(for: exercise) {
                Divider().overlay(ExTrainTheme.separator)
                InfoRow(label: "Library name", value: exercise.name)
            }

            if let instructions = exercise.instructions, !instructions.isEmpty {
                VStack(alignment: .leading, spacing: 6) {
                    Text("Instructions").font(.headline).foregroundStyle(ExTrainTheme.textPrimary).padding(.top, 6)
                    Text(instructions).font(.subheadline).foregroundStyle(ExTrainTheme.textSecondary)
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .exTrainCard()
    }

    private var historyTab: some View {
        Group {
            if isLoading {
                ProgressView().tint(ExTrainTheme.accent).frame(maxWidth: .infinity)
            } else if history.isEmpty {
                EmptyStateView(systemImage: "clock", title: "No history", message: "Log this exercise in a workout to see progress here.")
            } else {
                VStack(spacing: 12) {
                    if !progressPoints.isEmpty {
                        VStack(alignment: .leading, spacing: 10) {
                            Text(appState.progressMetric.chartTitle)
                                .font(.headline)
                                .foregroundStyle(ExTrainTheme.textPrimary)
                            ExerciseProgressChart(
                                points: progressPoints,
                                metric: appState.progressMetric,
                                units: appState.units
                            )
                        }
                        .exTrainCard()
                    }

                    ForEach(history) { entry in
                        VStack(alignment: .leading, spacing: 8) {
                            HStack {
                                Text(entry.workoutName).font(.subheadline.weight(.semibold)).foregroundStyle(ExTrainTheme.textPrimary)
                                Spacer()
                                Text(entry.date.formatted(date: .abbreviated, time: .omitted))
                                    .font(.caption).foregroundStyle(ExTrainTheme.textTertiary)
                            }
                            ForEach(entry.sets.indices, id: \.self) { index in
                                let set = entry.sets[index]
                                HStack {
                                    Text("Set \(index + 1)").font(.caption).foregroundStyle(ExTrainTheme.textTertiary)
                                    Spacer()
                                    Text("\(UnitsFormatter.displayWeight(set.weight, units: appState.units, includeUnit: false)) × \(set.reps ?? 0)")
                                        .font(.subheadline).foregroundStyle(ExTrainTheme.textPrimary)
                                }
                            }
                            if entry.highlightValue(for: appState.progressMetric) > 0 {
                                Text("\(appState.progressMetric.label) \(UnitsFormatter.displayWeight(entry.highlightValue(for: appState.progressMetric), units: appState.units))")
                                    .font(.caption.weight(.semibold)).foregroundStyle(ExTrainTheme.accent)
                            }
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .exTrainCard()
                    }
                }
            }
        }
    }

    private func refreshExercise() async {
        await appState.refreshExerciseCatalog()
        if let updated = appState.exerciseCatalog.first(where: { $0.id == exercise.id }) {
            exercise = updated
        }
    }

    private func loadHistory() async {
        guard appState.supabase.isConfigured else { return }
        isLoading = true
        defer { isLoading = false }

        let wes = await appState.supabase.fetchWorkoutExercises(exerciseId: exercise.id)
        guard !wes.isEmpty else { history = []; progressPoints = []; return }
        async let fetchedSets = appState.supabase.fetchSets(workoutExerciseIds: wes.map(\.id))
        async let workouts = appState.supabase.fetchWorkouts()
        let sets = await fetchedSets
        let allWorkouts = await workouts
        progressPoints = ExerciseProgressCalculator.sessionPoints(
            exerciseId: exercise.id,
            workoutExercises: wes,
            sets: sets,
            workouts: allWorkouts
        )
        let completedSets = sets.filter(\.completed)
        let workoutLookup = Dictionary(uniqueKeysWithValues: allWorkouts.map { ($0.id, $0) })
        let setsByWE = Dictionary(grouping: completedSets, by: \.workoutExerciseId)

        var entries: [HistoryEntry] = wes.compactMap { we in
            let weSets = (setsByWE[we.id] ?? []).sorted { $0.setIndex < $1.setIndex }
            guard !weSets.isEmpty, let workout = workoutLookup[we.workoutId] else { return nil }
            return HistoryEntry(date: workout.startedAt, workoutName: workout.displayName, sets: weSets)
        }
        entries.sort { $0.date > $1.date }
        history = entries
    }
}
