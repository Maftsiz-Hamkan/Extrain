//
//  AppState+Workout.swift
//  Extrain
//
//  Convenience flows for starting workouts, reused by Home, Workout hub and
//  Routines.
//

import Foundation

extension AppState {

    /// Start an empty workout and present the live workout cover.
    @discardableResult
    func startEmptyWorkout() async -> UUID? {
        guard !isStartingWorkout else { return nil }
        guard liveWorkoutId == nil, minimizedWorkout == nil else { return nil }
        isStartingWorkout = true
        defer { isStartingWorkout = false }

        do {
            let workout = try await workouts.startWorkout(name: nil, routineId: nil)
            minimizedWorkout = nil
            liveWorkoutId = workout.id
            Haptics.success()
            return workout.id
        } catch {
            handle(error)
            return nil
        }
    }

    /// Start a workout pre-populated from a routine's exercises.
    func startWorkout(from routine: Routine) async {
        guard !isStartingWorkout else { return }
        guard liveWorkoutId == nil, minimizedWorkout == nil else { return }
        isStartingWorkout = true
        defer { isStartingWorkout = false }

        var createdWorkoutId: UUID?

        do {
            async let routineExercisesTask = supabase.fetchRoutineExercises(routineId: routine.id)
            async let routineHistoryTask = workouts.previousSetValues(forRoutineId: routine.id)

            let routineExercises = await routineExercisesTask
            guard !routineExercises.isEmpty else {
                presentError("This routine has no exercises. Add exercises before starting.")
                return
            }

            let routineHistory = await routineHistoryTask
            let missingExerciseIds = routineExercises
                .map(\.exerciseId)
                .filter { exerciseId in
                    guard let history = routineHistory[exerciseId] else { return true }
                    return !hasMeaningfulHistory(history)
                }
            let globalHistory = await workouts.previousSetValues(forExerciseIds: missingExerciseIds)

            let workout = try await workouts.startWorkout(name: routine.name, routineId: routine.id)
            createdWorkoutId = workout.id

            for re in routineExercises.sorted(by: { $0.position < $1.position }) {
                let we = try await workouts.addExercise(
                    workoutId: workout.id,
                    exerciseId: re.exerciseId,
                    position: re.position,
                    syncImmediately: false
                )
                let pastSets = resolvedPastSets(
                    exerciseId: re.exerciseId,
                    routineHistory: routineHistory[re.exerciseId],
                    globalHistory: globalHistory
                )
                let setCount = max(1, re.targetSets ?? pastSets?.count ?? 3)
                for index in 0..<setCount {
                    let (weight, reps) = setValues(
                        at: index,
                        from: pastSets,
                        fallbackWeight: re.targetWeight,
                        fallbackReps: re.targetReps
                    )
                    _ = try await workouts.addSet(
                        workoutExerciseId: we.id,
                        setIndex: index,
                        weight: weight,
                        reps: reps,
                        setType: .normal,
                        syncImmediately: false
                    )
                }
            }

            minimizedWorkout = nil
            liveWorkoutId = workout.id
            Haptics.success()
        } catch {
            if let createdWorkoutId {
                try? await workouts.discardWorkout(id: createdWorkoutId)
            }
            handle(error)
        }
    }

    private func resolvedPastSets(
        exerciseId: UUID,
        routineHistory: [PreviousSetValues]?,
        globalHistory: [UUID: [PreviousSetValues]]
    ) -> [PreviousSetValues]? {
        if let routineHistory, hasMeaningfulHistory(routineHistory) {
            return routineHistory
        }
        return globalHistory[exerciseId]
    }

    private func hasMeaningfulHistory(_ history: [PreviousSetValues]) -> Bool {
        history.contains { ($0.weight ?? 0) > 0 || ($0.reps ?? 0) > 0 }
    }

    private func setValues(
        at index: Int,
        from history: [PreviousSetValues]?,
        fallbackWeight: Double?,
        fallbackReps: Int?
    ) -> (weight: Double?, reps: Int?) {
        guard let history, !history.isEmpty else {
            return (fallbackWeight, fallbackReps)
        }
        let entry = index < history.count ? history[index] : history[history.count - 1]
        let weight = entry.weight ?? fallbackWeight
        let reps = entry.reps ?? fallbackReps
        if weight != nil || reps != nil {
            return (weight, reps)
        }
        return (fallbackWeight, fallbackReps)
    }

    /// Resume an already-active workout (from the hub card or the floating bar).
    func resumeWorkout(_ workout: Workout) {
        minimizedWorkout = nil
        liveWorkoutId = workout.id
    }

    /// Resume *and* un-pause: reopens the live cover and continues the clock.
    func continueWorkout(_ workout: Workout) async {
        if workout.pausedAt != nil {
            try? await workouts.setPaused(workout: workout, paused: false)
        }
        resumeWorkout(workout)
    }

    /// Close the live cover but keep the workout running, surfacing the
    /// floating resume bar.
    func minimizeWorkout(_ workout: Workout) {
        minimizedWorkout = workout
        liveWorkoutId = nil
    }

    /// Fully clear live + minimized state (after finishing or discarding).
    func clearActiveWorkout() {
        minimizedWorkout = nil
        liveWorkoutId = nil
        // Completed-workout data changed — invalidate memoized PR/stat reads.
        workoutDataVersion += 1
        Task { await refreshPendingOfflineCount() }
    }

    /// Keep the floating resume bar in sync after renaming an active workout.
    func syncMinimizedWorkout(_ workout: Workout?) {
        guard let workout, minimizedWorkout?.id == workout.id else { return }
        minimizedWorkout = workout
    }
}
