//
//  LiveWorkoutView.swift
//  Extrain
//

import SwiftUI
import Combine

struct LiveWorkoutView: View {
    @Environment(AppState.self) private var appState

    let workoutId: UUID

    @State private var workout: Workout?
    @State private var liveExercises: [LiveExercise] = []
    @State private var catalog: [UUID: Exercise] = [:]
    @State private var isLoading = true

    @State private var now = Date()
    @State private var showExercisePicker = false
    @State private var showFinish = false
    @State private var showPlateCalc = false
    @State private var showDiscardConfirm = false
    @State private var exerciseToRename: Exercise?
    @State private var showRenameWorkout = false

    // Rest timer
    @State private var restEndDate: Date?
    @State private var restStartedAt: Date?
    @State private var restExerciseName: String?
    /// Whether we've already pushed the single "final seconds" Live Activity
    /// update for the current rest period (the widget otherwise self-counts).
    @State private var didSignalRestUrgent = false

    private let restUrgentThreshold = 5
    private let timer = Timer.publish(every: 1, on: .main, in: .common).autoconnect()

    var body: some View {
        NavigationStack {
            ZStack {
                ExTrainTheme.background.ignoresSafeArea()

                VStack(spacing: 0) {
                    header
                    if isLoading {
                        Spacer(); ProgressView().tint(ExTrainTheme.accent); Spacer()
                    } else {
                        exercisesList
                    }
                }
                .overlay(alignment: .bottom) {
                    if let endDate = restEndDate, let startedAt = restStartedAt, let name = restExerciseName {
                        RestTimerOverlay(
                            exerciseName: name,
                            startedAt: startedAt,
                            endDate: endDate,
                            now: now,
                            onAdd: { adjustRest(by: 15) },
                            onSubtract: { adjustRest(by: -15) },
                            onSkip: { skipRest() }
                        )
                        .padding(.bottom, 112)
                        .transition(.scale(scale: 0.94).combined(with: .opacity))
                    }
                }
            }
            .toolbar(.hidden, for: .navigationBar)
            .toolbar {
                ToolbarItemGroup(placement: .keyboard) {
                    Spacer()
                    Button("Done") { KeyboardDismiss.dismiss() }
                        .fontWeight(.semibold)
                }
            }
            .keyboardDoneAccessory()
        }
        .task { await load() }
        .onDisappear {
            // End/reconcile the rest Live Activity whenever the live cover is
            // removed (minimize, finish, discard, dismiss). Backgrounding while
            // the cover is still presented does NOT fire this, so a legitimate
            // background rest timer keeps counting down.
            RestTimerActivityManager.end()
        }
        .onReceive(timer) { value in
            now = value
            guard let end = restEndDate, let started = restStartedAt, let name = restExerciseName else { return }
            if value >= end {
                skipRest(playCompletionSound: true)
                return
            }
            // The Live Activity self-counts from endDate (Text/ProgressView
            // timerInterval), so it needs no per-second push. Send a single
            // update when entering the final urgent window so the widget can
            // switch to its red "last seconds" styling.
            let remaining = max(0, Int(end.timeIntervalSince(value).rounded(.up)))
            if remaining <= restUrgentThreshold && !didSignalRestUrgent {
                didSignalRestUrgent = true
                RestTimerActivityManager.update(
                    exerciseName: name,
                    startedAt: started,
                    endDate: end,
                    remainingSeconds: remaining
                )
            }
        }
        .sheet(isPresented: $showExercisePicker) {
            ExercisePickerSheet { exercise in
                Task { await addExercise(exercise) }
            }
            .environment(appState)
        }
        .sheet(isPresented: $showPlateCalc) {
            PlateCalculatorSheet(units: appState.units)
                .presentationDetents([.medium, .large])
        }
        .sheet(isPresented: $showFinish) {
            FinishWorkoutSheet(
                defaultName: workoutNameForFinish,
                durationSeconds: elapsed,
                totalVolumeKg: totalVolume,
                completedSets: completedSetCount,
                units: appState.units
            ) { name, notes in
                await finish(name: name, notes: notes)
            }
            .environment(appState)
        }
        .sheet(item: $exerciseToRename) { exercise in
            RenameExerciseSheet(
                exercise: exercise,
                initialName: appState.displayName(for: exercise)
            ) {
                await refreshCatalogAndRebuild()
            }
            .environment(appState)
            .presentationDetents([.medium])
        }
        .sheet(isPresented: $showRenameWorkout) {
            RenameWorkoutSheet(initialName: workoutNameForEditing) { name in
                await saveWorkoutName(name)
            }
            .presentationDetents([.medium])
        }
        .confirmationDialog("Discard workout?", isPresented: $showDiscardConfirm) {
            Button("Discard", role: .destructive) { Task { await discard() } }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("This permanently deletes the current workout.")
        }
    }

    // MARK: - Header

    private var header: some View {
        VStack(spacing: 14) {
            HStack {
                Button {
                    if let workout {
                        appState.minimizeWorkout(workout)
                    } else {
                        appState.liveWorkoutId = nil
                    }
                } label: {
                    Image(systemName: "chevron.down")
                        .font(.headline)
                        .foregroundStyle(ExTrainTheme.textSecondary)
                        .frame(width: 40, height: 40)
                        .background(ExTrainTheme.surface, in: Circle())
                }
                Spacer()
                VStack(spacing: 4) {
                    Button { showRenameWorkout = true } label: {
                        HStack(spacing: 6) {
                            Text(workout?.displayName ?? "Workout")
                                .font(.headline)
                                .lineLimit(1)
                            Image(systemName: "pencil")
                                .font(.caption.weight(.semibold))
                        }
                        .foregroundStyle(ExTrainTheme.textPrimary)
                    }
                    .buttonStyle(.plain)
                    Text(UnitsFormatter.formatDuration(elapsed))
                        .font(.system(.title2, design: .rounded).weight(.bold).monospacedDigit())
                        .foregroundStyle(isPaused ? ExTrainTheme.warning : ExTrainTheme.textPrimary)
                }
                Spacer()
                Button {
                    Task { await togglePause() }
                } label: {
                    Image(systemName: isPaused ? "play.fill" : "pause.fill")
                        .font(.headline)
                        .foregroundStyle(ExTrainTheme.accent)
                        .frame(width: 40, height: 40)
                        .background(ExTrainTheme.surface, in: Circle())
                }
            }

            HStack(spacing: 12) {
                miniStat("Volume", VolumeFormatter.display(totalVolume, units: appState.units))
                miniStat("Sets", "\(completedSetCount)")
                miniStat("Exercises", "\(liveExercises.count)")
            }
        }
        .padding(.horizontal, ExTrainTheme.screenPadding)
        .padding(.top, 8)
        .padding(.bottom, 14)
    }

    private func miniStat(_ title: String, _ value: String) -> some View {
        VStack(spacing: 2) {
            Text(value).font(.headline).foregroundStyle(ExTrainTheme.textPrimary)
            Text(title.uppercased()).font(.caption2.weight(.semibold)).foregroundStyle(ExTrainTheme.textTertiary)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 10)
        .background(ExTrainTheme.surface, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
    }

    // MARK: - List

    private var exercisesList: some View {
        ScrollView {
            VStack(spacing: 16) {
                if liveExercises.isEmpty {
                    EmptyStateView(
                        systemImage: "dumbbell",
                        title: "No exercises yet",
                        message: "Add your first exercise to start logging sets.",
                        actionTitle: "Add exercise",
                        action: { showExercisePicker = true }
                    )
                    .padding(.top, 20)
                } else {
                    ForEach($liveExercises) { $live in
                        ExerciseCardView(
                            live: $live,
                            displayName: appState.displayName(for: live.exercise),
                            units: appState.units,
                            onAddSet: { Task { await addSet(to: live) } },
                            onPersistSet: { set in Task { await persist(set) } },
                            onDeleteSet: { set in Task { await deleteSet(set, from: live) } },
                            onDeleteExercise: { Task { await deleteExercise(live) } },
                            onSetCompleted: { _ in
                                startRest(
                                    seconds: live.restSeconds,
                                    exerciseName: appState.displayName(for: live.exercise)
                                )
                            },
                            onRestSecondsChanged: { seconds in
                                Task { await appState.setExerciseRestSeconds(seconds, for: live.exercise.id) }
                            },
                            onRename: { exerciseToRename = live.exercise }
                        )
                    }
                }

                actionButtons
            }
            .padding(.horizontal, ExTrainTheme.screenPadding)
            .padding(.bottom, 40)
            .frame(maxWidth: .infinity)
            .background {
                Color.clear
                    .contentShape(Rectangle())
                    .onTapGesture { KeyboardDismiss.dismiss() }
            }
        }
        .scrollDismissesKeyboard(.interactively)
    }

    private var actionButtons: some View {
        VStack(spacing: 12) {
            HStack(spacing: 12) {
                PrimaryButton(title: "Add Exercise", systemImage: "plus", role: .tinted) {
                    showExercisePicker = true
                }
                Button {
                    Haptics.tap()
                    showPlateCalc = true
                } label: {
                    Image(systemName: "circle.grid.2x2.fill")
                        .font(.headline)
                        .foregroundStyle(ExTrainTheme.textSecondary)
                        .frame(width: 54, height: 54)
                        .background(ExTrainTheme.surface, in: RoundedRectangle(cornerRadius: ExTrainTheme.smallCornerRadius, style: .continuous))
                }
                .buttonStyle(.plain)
            }

            PrimaryButton(title: "Finish Workout", systemImage: "checkmark", isEnabled: !liveExercises.isEmpty) {
                showFinish = true
            }

            Button("Discard Workout", role: .destructive) {
                showDiscardConfirm = true
            }
            .font(.subheadline)
            .foregroundStyle(ExTrainTheme.danger)
            .padding(.top, 4)
        }
        .padding(.top, 8)
    }

    // MARK: - Derived

    private var isPaused: Bool { workout?.pausedAt != nil }

    private var elapsed: Int {
        guard let workout else { return 0 }
        return UnitsFormatter.workoutElapsedSeconds(
            startedAt: workout.startedAt,
            pausedSeconds: workout.pausedSeconds,
            pausedAt: workout.pausedAt,
            now: now
        )
    }

    private var totalVolume: Double {
        UnitsFormatter.roundStoredKg(
            liveExercises.flatMap(\.sets).reduce(0) { $0 + $1.volume }
        )
    }

    private var completedSetCount: Int {
        liveExercises.flatMap(\.sets).filter(\.completed).count
    }

    private var workoutNameForEditing: String {
        if let name = workout?.name?.trimmingCharacters(in: .whitespacesAndNewlines), !name.isEmpty {
            return name
        }
        return Workout.suggestedName(startedAt: workout?.startedAt ?? Date())
    }

    private var workoutNameForFinish: String {
        workoutNameForEditing
    }

    // MARK: - Loading

    private func load() async {
        if catalog.isEmpty {
            if appState.exerciseCatalog.isEmpty {
                await appState.refreshExerciseCatalog()
            }
            catalog = Dictionary(uniqueKeysWithValues: appState.exerciseCatalog.map { ($0.id, $0) })
        }
        workout = await appState.workouts.loadWorkout(id: workoutId)
        if appState.exerciseRestByExerciseId.isEmpty {
            await appState.loadExercisePreferences()
        }
        await rebuild()
        isLoading = false
    }

    private func rebuild() async {
        let exercises = await appState.workouts.loadExercises(workoutId: workoutId)
        let sets = await appState.workouts.loadSets(workoutExerciseIds: exercises.map(\.id))
        liveExercises = LiveExerciseAssembler
            .assemble(exercises: exercises, sets: sets, catalog: catalog)
            .map { built in
                var live = built
                live.restSeconds = appState.restSeconds(for: live.workoutExercise.exerciseId)
                applySuggestions(to: &live)
                return live
            }
    }

    private func refreshCatalogAndRebuild() async {
        await appState.refreshExerciseCatalog()
        catalog = Dictionary(uniqueKeysWithValues: appState.exerciseCatalog.map { ($0.id, $0) })
        await rebuild()
    }

    /// Pre-fill incomplete sets 2+ from set 1 values (muted until edited).
    private func applySuggestions(to live: inout LiveExercise) {
        guard let first = live.sets.first,
              let w = first.weight, let r = first.reps, w > 0, r > 0 else { return }
        for i in 1..<live.sets.count where !live.sets[i].completed {
            live.sets[i].weight = w
            live.sets[i].reps = r
            live.suggestedSetIds.insert(live.sets[i].id)
        }
    }

    // MARK: - Actions

    private func togglePause() async {
        guard let workout else { return }
        do {
            try await appState.workouts.setPaused(workout: workout, paused: !isPaused)
            self.workout = await appState.workouts.loadWorkout(id: workoutId)
            Haptics.medium()
        } catch { appState.handle(error) }
    }

    private func addExercise(_ exercise: Exercise) async {
        do {
            let we = try await appState.workouts.addExercise(
                workoutId: workoutId,
                exerciseId: exercise.id,
                position: liveExercises.count
            )
            _ = try await appState.workouts.addSet(workoutExerciseId: we.id, setIndex: 0, weight: nil, reps: nil, setType: .normal)
            await rebuild()
            Haptics.success()
        } catch { appState.handle(error) }
    }

    private func deleteExercise(_ live: LiveExercise) async {
        do {
            try await appState.workouts.deleteExercise(workoutId: workoutId, workoutExerciseId: live.id)
            await rebuild()
        } catch { appState.handle(error) }
    }

    private func addSet(to live: LiveExercise) async {
        let last = live.sets.last
        do {
            _ = try await appState.workouts.addSet(
                workoutExerciseId: live.id,
                setIndex: live.sets.count,
                weight: last?.weight,
                reps: last?.reps,
                setType: .normal
            )
            await rebuild()
            Haptics.tap()
        } catch { appState.handle(error) }
    }

    private func persist(_ set: WorkoutSet) async {
        do { try await appState.workouts.updateSet(set) }
        catch { appState.handle(error) }
    }

    private func deleteSet(_ set: WorkoutSet, from live: LiveExercise) async {
        do {
            try await appState.workouts.deleteSet(set)
            await rebuild()
        } catch { appState.handle(error) }
    }

    private func finish(name: String, notes: String) async {
        skipRest()
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        let finalName = trimmed.isEmpty ? Workout.suggestedName(startedAt: workout?.startedAt ?? Date()) : trimmed
        do {
            try await appState.workouts.finishWorkout(
                id: workoutId,
                name: finalName,
                notes: notes.isEmpty ? nil : notes,
                durationSeconds: elapsed,
                totalVolume: totalVolume
            )
            Haptics.success()
            appState.clearActiveWorkout()
        } catch { appState.handle(error) }
    }

    private func saveWorkoutName(_ name: String) async {
        do {
            try await appState.workouts.updateWorkoutName(id: workoutId, name: name)
            workout = await appState.workouts.loadWorkout(id: workoutId)
            appState.syncMinimizedWorkout(workout)
            Haptics.success()
        } catch {
            appState.handle(error)
        }
    }

    private func discard() async {
        skipRest()
        do {
            try await appState.workouts.discardWorkout(id: workoutId)
            appState.clearActiveWorkout()
        } catch { appState.handle(error) }
    }

    // MARK: - Rest timer

    private func startRest(seconds: Int, exerciseName: String) {
        let started = Date()
        let end = started.addingTimeInterval(TimeInterval(seconds))
        restStartedAt = started
        restEndDate = end
        restExerciseName = exerciseName
        didSignalRestUrgent = false
        RestTimerActivityManager.start(exerciseName: exerciseName, startedAt: started, endDate: end)
        Haptics.medium()
    }

    private func adjustRest(by seconds: Int) {
        guard let end = restEndDate, let started = restStartedAt, let name = restExerciseName else { return }
        let updated = end.addingTimeInterval(TimeInterval(seconds))
        let earliest = started.addingTimeInterval(1)
        restEndDate = max(updated, earliest)
        if let endDate = restEndDate {
            let remaining = max(0, Int(endDate.timeIntervalSinceNow.rounded(.up)))
            // User action — push the new endDate and re-arm the urgent signal.
            didSignalRestUrgent = remaining <= restUrgentThreshold
            RestTimerActivityManager.update(
                exerciseName: name,
                startedAt: started,
                endDate: endDate,
                remainingSeconds: remaining
            )
        }
    }

    private func skipRest(playCompletionSound: Bool = false) {
        restEndDate = nil
        restStartedAt = nil
        restExerciseName = nil
        didSignalRestUrgent = false
        RestTimerActivityManager.end()
        if playCompletionSound {
            RestTimerSound.playCompletion()
        }
    }
}
