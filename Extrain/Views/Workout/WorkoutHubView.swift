//
//  WorkoutHubView.swift
//  Extrain
//

import SwiftUI

struct WorkoutHubView: View {
    @Environment(AppState.self) private var appState

    @State private var workouts: [Workout] = []
    @State private var isStarting = false
    @State private var showDiscardConfirm = false
    @State private var showRoutines = false
    @State private var showExercises = false
    @State private var workoutToDelete: Workout?
    @State private var selectedWorkout: Workout?

    private var activeWorkout: Workout? { workouts.first(where: { $0.isActive }) }
    private var completed: [Workout] { workouts.filter { !$0.isActive } }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 22) {
                    ScreenHeaderView(title: "Workout", subtitle: "Train")

                    if let active = activeWorkout {
                        activeCard(active)
                    }

                    exerciseLibraryButton

                    startCard

                    routinesSection

                    recentSection
                }
                .padding(.horizontal, ExTrainTheme.screenPadding)
                .padding(.vertical, 16)
            }
            .toolbar(.hidden, for: .navigationBar)
            .navigationDestination(isPresented: $showRoutines) {
                RoutinesView().environment(appState)
            }
            .navigationDestination(isPresented: $showExercises) {
                ExercisesView().environment(appState)
            }
            .navigationDestination(item: $selectedWorkout) { workout in
                WorkoutHistoryView(workout: workout).environment(appState)
            }
            .refreshable { await load() }
            .task { await load() }
            .onChange(of: appState.liveWorkoutId) { _, newValue in
                if newValue == nil { Task { await load() } }
            }
            .confirmationDialog("Discard active workout?", isPresented: $showDiscardConfirm) {
                Button("Discard", role: .destructive) { Task { await discardActive() } }
                Button("Cancel", role: .cancel) {}
            } message: {
                Text("This will permanently delete the in-progress workout.")
            }
            .confirmationDialog("Delete this workout?", isPresented: deleteBinding, presenting: workoutToDelete) { workout in
                Button("Delete", role: .destructive) { Task { await deleteWorkout(workout) } }
                Button("Cancel", role: .cancel) {}
            } message: { _ in
                Text("This permanently removes the workout and its logged sets.")
            }
        }
    }

    // MARK: - Cards

    private func activeCard(_ workout: Workout) -> some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack {
                Label("In Progress", systemImage: "circle.fill")
                    .font(.caption.weight(.bold))
                    .foregroundStyle(ExTrainTheme.accent)
                Spacer()
                Text(workout.startedAt.formatted(date: .omitted, time: .shortened))
                    .font(.caption)
                    .foregroundStyle(ExTrainTheme.textTertiary)
            }
            Text(workout.displayName)
                .font(.title3.weight(.bold))
                .foregroundStyle(ExTrainTheme.textPrimary)
            HStack(spacing: 12) {
                PrimaryButton(title: "Resume", systemImage: "play.fill") {
                    Task { await appState.continueWorkout(workout) }
                }
                PrimaryButton(title: "Discard", role: .destructive) {
                    showDiscardConfirm = true
                }
            }
        }
        .exTrainCard()
        .overlay(
            RoundedRectangle(cornerRadius: ExTrainTheme.cornerRadius, style: .continuous)
                .stroke(ExTrainTheme.accent.opacity(0.4), lineWidth: 1.5)
        )
    }

    private var exerciseLibraryButton: some View {
        Button {
            Haptics.tap()
            showExercises = true
        } label: {
            HStack(spacing: 10) {
                Image(systemName: "list.bullet.rectangle.fill")
                    .font(.subheadline)
                    .foregroundStyle(ExTrainTheme.accent)
                    .frame(width: 30, height: 30)
                    .background(ExTrainTheme.accent.opacity(0.14), in: RoundedRectangle(cornerRadius: 9, style: .continuous))

                Text("Exercises")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(ExTrainTheme.textPrimary)

                Spacer()

                Image(systemName: "chevron.right")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(ExTrainTheme.textTertiary)
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 10)
            .background(ExTrainTheme.surface, in: RoundedRectangle(cornerRadius: ExTrainTheme.smallCornerRadius, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: ExTrainTheme.smallCornerRadius, style: .continuous)
                    .stroke(ExTrainTheme.cardStroke, lineWidth: 1)
            )
        }
        .buttonStyle(.plain)
    }

    private var startCard: some View {
        Button {
            Task { await startEmpty() }
        } label: {
            HStack {
                VStack(alignment: .leading, spacing: 6) {
                    Text("Start Empty Workout")
                        .font(.title3.weight(.bold))
                        .foregroundStyle(.white)
                    Text("Build it as you go")
                        .font(.subheadline)
                        .foregroundStyle(.white.opacity(0.85))
                }
                Spacer()
                if isStarting {
                    ProgressView().tint(.white)
                } else {
                    Image(systemName: "plus.circle.fill").font(.title).foregroundStyle(.white)
                }
            }
            .padding(20)
            .background(ExTrainTheme.quickStartGradient)
            .clipShape(RoundedRectangle(cornerRadius: ExTrainTheme.cornerRadius, style: .continuous))
        }
        .buttonStyle(.plain)
        .disabled(activeWorkout != nil || isStarting)
        .opacity(activeWorkout != nil ? 0.5 : 1)
    }

    private var routinesSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            SectionTitle("Routines", actionTitle: "Manage") {
                showRoutines = true
            }

            if appState.routines.isEmpty {
                EmptyStateView(
                    systemImage: "square.stack.3d.up",
                    title: "No routines",
                    message: "Create reusable routines to start workouts faster.",
                    actionTitle: "New routine",
                    action: { showRoutines = true }
                )
            } else {
                ForEach(appState.routines.prefix(4)) { routine in
                    RoutineStartRow(
                        routine: routine,
                        isDisabled: activeWorkout != nil || appState.isStartingWorkout,
                        isLoading: appState.isStartingWorkout
                    ) {
                        Task { await startRoutine(routine) }
                    }
                    .environment(appState)
                }
            }
        }
    }

    private var recentSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            SectionTitle("Recent")
            if completed.isEmpty {
                EmptyStateView(systemImage: "clock", title: "No history", message: "Finished workouts will appear here.")
            } else {
                ForEach(completed.prefix(6)) { workout in
                    SwipeToDelete(onDelete: { workoutToDelete = workout },
                                  onTap: { selectedWorkout = workout }) {
                        WorkoutRowView(workout: workout, units: appState.units)
                    }
                }
            }
        }
    }

    // MARK: - Actions

    private func load() async {
        async let w = appState.supabase.fetchWorkouts()
        async let r = appState.refreshRoutines()
        var fetched = await w
        _ = await r
        // In demo mode include the in-memory active workout.
        if let active = await appState.workouts.activeWorkout(), !fetched.contains(where: { $0.id == active.id }) {
            fetched.insert(active, at: 0)
        }
        workouts = fetched
    }

    private func startEmpty() async {
        guard !isStarting, activeWorkout == nil else { return }
        isStarting = true
        await appState.startEmptyWorkout()
        isStarting = false
    }

    private func startRoutine(_ routine: Routine) async {
        guard activeWorkout == nil, !appState.isStartingWorkout else { return }
        await appState.startWorkout(from: routine)
    }

    private var deleteBinding: Binding<Bool> {
        Binding(get: { workoutToDelete != nil }, set: { if !$0 { workoutToDelete = nil } })
    }

    private func deleteWorkout(_ workout: Workout) async {
        do {
            try await appState.workouts.discardWorkout(id: workout.id)
            if appState.minimizedWorkout?.id == workout.id || appState.liveWorkoutId == workout.id {
                appState.clearActiveWorkout()
            }
            await load()
        } catch {
            appState.handle(error)
        }
        workoutToDelete = nil
    }

    private func discardActive() async {
        guard let active = activeWorkout else { return }
        do {
            try await appState.workouts.discardWorkout(id: active.id)
            appState.clearActiveWorkout()
            await load()
        } catch {
            appState.handle(error)
        }
    }
}

struct RoutineStartRow: View {
    @Environment(AppState.self) private var appState
    var routine: Routine
    var isDisabled: Bool
    var isLoading: Bool = false
    var onStart: () -> Void

    var body: some View {
        HStack(spacing: 12) {
            NavigationLink {
                RoutineDetailView(routine: routine).environment(appState)
            } label: {
                HStack(spacing: 12) {
                    ZStack {
                        RoundedRectangle(cornerRadius: 12, style: .continuous)
                            .fill(ExTrainTheme.accent.opacity(0.15)).frame(width: 44, height: 44)
                        Image(systemName: "square.stack.3d.up.fill").foregroundStyle(ExTrainTheme.accent)
                    }
                    VStack(alignment: .leading, spacing: 2) {
                        Text(routine.name).font(.headline).foregroundStyle(ExTrainTheme.textPrimary)
                        if let split = routine.splitType {
                            Text(split.label).font(.caption).foregroundStyle(ExTrainTheme.textTertiary)
                        }
                    }
                    Spacer()
                    Image(systemName: "pencil").foregroundStyle(ExTrainTheme.textTertiary)
                }
            }
            .buttonStyle(.plain)

            Button {
                guard !isLoading else { return }
                Haptics.tap()
                onStart()
            } label: {
                Group {
                    if isLoading {
                        ProgressView().tint(.black)
                    } else {
                        Image(systemName: "play.fill")
                            .foregroundStyle(.black)
                    }
                }
                .frame(width: 40, height: 40)
                .background(ExTrainTheme.accent, in: Circle())
            }
            .buttonStyle(.plain)
            .disabled(isDisabled || isLoading)
            .opacity(isDisabled ? 0.4 : 1)
        }
        .exTrainCard()
    }
}
