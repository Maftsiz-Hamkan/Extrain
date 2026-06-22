//
//  WorkoutBackend.swift
//  Extrain
//
//  Storage seam for the live-workout flow. Demo mode (no Supabase configured)
//  uses `InMemoryWorkoutBackend`; the production path currently lives inline in
//  WorkoutRepository's remote/offline branches.
//
//  TODO(architecture): introduce a `RemoteWorkoutBackend` that wraps the
//  Supabase + cache + offline-queue calls so WorkoutRepository can hold a single
//  `WorkoutBackend` and drop its `if isDemo` branches entirely. This file does
//  the safe first step — extracting the demo store as a cohesive unit behind the
//  protocol — without touching the production path.
//

import Foundation

/// The demo-mode subset of workout storage operations. Kept intentionally
/// narrow: only what the in-memory store needs to back the live-workout flow.
protocol WorkoutBackend: AnyObject {
    // Reads
    func workout(id: UUID) -> Workout?
    func activeWorkout() -> Workout?
    func exercises(workoutId: UUID) -> [WorkoutExercise]
    func sets(workoutExerciseIds: [UUID]) -> [WorkoutSet]

    // Lifecycle
    func insert(_ workout: Workout)
    func replace(_ workout: Workout)
    func discard(id: UUID)

    // Exercises within a workout
    func addExercise(_ exercise: WorkoutExercise, workoutId: UUID)
    func deleteExercise(workoutId: UUID, workoutExerciseId: UUID)

    // Sets
    func addSet(_ set: WorkoutSet)
    func updateSet(_ set: WorkoutSet)
    func deleteSet(_ set: WorkoutSet)

    // History (used to seed routines / show previous values)
    func completedWorkouts() -> [Workout]
    func rawExercises(workoutId: UUID) -> [WorkoutExercise]
    func rawSets(workoutExerciseId: UUID) -> [WorkoutSet]
}

/// In-memory store used when Supabase isn't configured ("Continue without
/// Supabase"). Plain reference type accessed synchronously from the repository,
/// preserving the exact semantics of the previous inline dictionaries.
final class InMemoryWorkoutBackend: WorkoutBackend {

    private var workoutsById: [UUID: Workout] = [:]
    private var exercisesByWorkout: [UUID: [WorkoutExercise]] = [:]   // keyed by workout id
    private var setsByExercise: [UUID: [WorkoutSet]] = [:]            // keyed by workout_exercise id

    // MARK: - Reads

    func workout(id: UUID) -> Workout? { workoutsById[id] }

    func activeWorkout() -> Workout? { workoutsById.values.first { $0.isActive } }

    func exercises(workoutId: UUID) -> [WorkoutExercise] {
        (exercisesByWorkout[workoutId] ?? []).sorted { $0.position < $1.position }
    }

    func sets(workoutExerciseIds: [UUID]) -> [WorkoutSet] {
        workoutExerciseIds.flatMap { setsByExercise[$0] ?? [] }.sorted { $0.setIndex < $1.setIndex }
    }

    // MARK: - Lifecycle

    func insert(_ workout: Workout) { workoutsById[workout.id] = workout }

    /// Upsert an existing workout (pause/rename/finish all funnel through here).
    func replace(_ workout: Workout) { workoutsById[workout.id] = workout }

    func discard(id: UUID) {
        for we in exercisesByWorkout[id] ?? [] { setsByExercise[we.id] = nil }
        exercisesByWorkout[id] = nil
        workoutsById[id] = nil
    }

    // MARK: - Exercises

    func addExercise(_ exercise: WorkoutExercise, workoutId: UUID) {
        exercisesByWorkout[workoutId, default: []].append(exercise)
    }

    func deleteExercise(workoutId: UUID, workoutExerciseId: UUID) {
        exercisesByWorkout[workoutId]?.removeAll { $0.id == workoutExerciseId }
        setsByExercise[workoutExerciseId] = nil
    }

    // MARK: - Sets

    func addSet(_ set: WorkoutSet) {
        setsByExercise[set.workoutExerciseId, default: []].append(set)
    }

    func updateSet(_ set: WorkoutSet) {
        if let idx = setsByExercise[set.workoutExerciseId]?.firstIndex(where: { $0.id == set.id }) {
            setsByExercise[set.workoutExerciseId]?[idx] = set
        }
    }

    func deleteSet(_ set: WorkoutSet) {
        setsByExercise[set.workoutExerciseId]?.removeAll { $0.id == set.id }
    }

    // MARK: - History

    func completedWorkouts() -> [Workout] {
        workoutsById.values.filter { !$0.isActive }
    }

    func rawExercises(workoutId: UUID) -> [WorkoutExercise] {
        exercisesByWorkout[workoutId] ?? []
    }

    func rawSets(workoutExerciseId: UUID) -> [WorkoutSet] {
        setsByExercise[workoutExerciseId] ?? []
    }
}
