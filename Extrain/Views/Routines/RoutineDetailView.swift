//
//  RoutineDetailView.swift
//  Extrain
//

import SwiftUI

struct RoutineDetailView: View {
    @Environment(AppState.self) private var appState
    @Environment(\.dismiss) private var dismiss
    let routine: Routine

    @State private var items: [RoutineExerciseDetail] = []
    @State private var showPicker = false
    @State private var isStarting = false
    @State private var exerciseToRename: Exercise?
    @State private var showDeleteConfirm = false

    private var existingIds: Set<UUID> { Set(items.map { $0.routineExercise.exerciseId }) }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                if let notes = routine.notes, !notes.isEmpty {
                    Text(notes).font(.subheadline).foregroundStyle(ExTrainTheme.textSecondary)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .exTrainCard()
                }

                PrimaryButton(
                    title: "Start Workout",
                    systemImage: "play.fill",
                    isLoading: isStarting || appState.isStartingWorkout,
                    isEnabled: !items.isEmpty && !appState.isStartingWorkout
                ) {
                    Task { await start() }
                }

                SectionTitle("Exercises", actionTitle: "Add") { showPicker = true }

                if items.isEmpty {
                    EmptyStateView(
                        systemImage: "dumbbell",
                        title: "No exercises",
                        message: "Add exercises with target sets and reps.",
                        actionTitle: "Add exercise",
                        action: { showPicker = true }
                    )
                } else {
                    ForEach(items) { item in
                        SwipeToDelete(
                            onDelete: { Task { await remove(item) } },
                            handle: .trailingHandle(width: 44)
                        ) {
                            exerciseRow(item)
                        }
                    }
                }
            }
            .padding(.horizontal, ExTrainTheme.screenPadding)
            .padding(.vertical, 16)
        }
        .background(ExTrainTheme.background)
        .navigationTitle(routine.name)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Menu {
                    Button {
                        showPicker = true
                    } label: {
                        Label("Edit Routine", systemImage: "pencil")
                    }

                    Button(role: .destructive) {
                        showDeleteConfirm = true
                    } label: {
                        Label("Delete Routine", systemImage: "trash")
                    }
                } label: {
                    Image(systemName: "ellipsis.circle")
                }
                .tint(ExTrainTheme.accent)
            }
        }
        .task { await load() }
        .sheet(isPresented: $showPicker) {
            ExercisePickerSheet(excludedIds: existingIds, dismissOnPick: false) { exercise in
                Task { await add(exercise) }
            }
            .environment(appState)
        }
        .sheet(item: $exerciseToRename) { exercise in
            RenameExerciseSheet(
                exercise: exercise,
                initialName: appState.displayName(for: exercise)
            ) {
                await load()
            }
            .environment(appState)
            .presentationDetents([.medium])
        }
        .confirmationDialog("Delete routine?", isPresented: $showDeleteConfirm) {
            Button("Delete", role: .destructive) { Task { await deleteRoutine() } }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("This permanently removes the routine and its exercises.")
        }
    }

    private func exerciseRow(_ item: RoutineExerciseDetail) -> some View {
        HStack(spacing: 12) {
            VStack(alignment: .leading, spacing: 3) {
                Text(appState.displayName(for: item.exercise)).font(.headline).foregroundStyle(ExTrainTheme.textPrimary)
                if appState.hasDisplayAlias(for: item.exercise) {
                    Text(item.exercise.name).font(.caption).foregroundStyle(ExTrainTheme.textTertiary)
                }
                Text(targetLabel(item.routineExercise)).font(.caption).foregroundStyle(ExTrainTheme.textTertiary)
            }
            Spacer()
        }
        .exTrainCard(showsStroke: false)
        .contextMenu {
            Button {
                exerciseToRename = item.exercise
            } label: {
                Label("Rename", systemImage: "pencil")
            }
        }
    }

    private func targetLabel(_ re: RoutineExercise) -> String {
        let sets = re.targetSets ?? 3
        let reps = re.targetReps ?? 10
        return "\(sets) sets × \(reps) reps"
    }

    // MARK: - Actions

    private func load() async {
        if appState.exerciseCatalog.isEmpty {
            await appState.refreshExerciseCatalog()
        }
        let lookup = Dictionary(uniqueKeysWithValues: appState.exerciseCatalog.map { ($0.id, $0) })
        let res = await appState.supabase.fetchRoutineExercises(routineId: routine.id)
        items = res.compactMap { re in
            guard let exercise = lookup[re.exerciseId] else { return nil }
            return RoutineExerciseDetail(routineExercise: re, exercise: exercise)
        }
    }

    private func add(_ exercise: Exercise) async {
        guard !existingIds.contains(exercise.id) else { return }   // duplicate prevention
        do {
            try await appState.supabase.addRoutineExercise(routineId: routine.id, exerciseId: exercise.id, position: items.count)
            Haptics.success()
            await load()
        } catch { appState.handle(error) }
    }

    private func remove(_ item: RoutineExerciseDetail) async {
        do {
            try await appState.supabase.deleteRoutineExercise(id: item.routineExercise.id)
            await load()
        } catch { appState.handle(error) }
    }

    private func start() async {
        guard !appState.isStartingWorkout else { return }
        isStarting = true
        defer { isStarting = false }
        await appState.startWorkout(from: routine)
    }

    private func deleteRoutine() async {
        do {
            try await appState.supabase.deleteRoutine(id: routine.id)
            await appState.refreshRoutines()
            Haptics.success()
            dismiss()
        } catch {
            appState.handle(error)
        }
    }
}
