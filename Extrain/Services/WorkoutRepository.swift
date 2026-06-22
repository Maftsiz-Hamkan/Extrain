//
//  WorkoutRepository.swift
//  Extrain
//
//  All workout *mutations* (and the live-workout reads that back them). When
//  Supabase isn't configured it transparently falls back to an in-memory store
//  so the headline live-workout flow still works in demo mode.
//

import Foundation
import Observation
import Supabase

@Observable
final class WorkoutRepository {

    private let service: SupabaseService
    private let cache: LocalDataCache
    private let syncEngine: OfflineSyncEngine
    private var client: SupabaseClient? { service.client }

    // In-memory store for demo mode (no Supabase configured). Encapsulated in a
    // dedicated backend so demo bookkeeping lives in one place rather than being
    // scattered across every mutation.
    private let demo: InMemoryWorkoutBackend = InMemoryWorkoutBackend()

    init(service: SupabaseService, cache: LocalDataCache, syncEngine: OfflineSyncEngine) {
        self.service = service
        self.cache = cache
        self.syncEngine = syncEngine
    }

    private var isDemo: Bool { client == nil }

    private func isOnline() async -> Bool {
        await MainActor.run { NetworkMonitor.shared.isConnected }
    }

    // MARK: - Reads (live workout)

    func loadWorkout(id: UUID) async -> Workout? {
        if isDemo { return demo.workout(id: id) }
        if await isOnline(), let client {
            do {
                let workout: Workout = try await client
                    .from("workouts")
                    .select()
                    .eq("id", value: id.uuidString)
                    .single()
                    .execute()
                    .value
                await cache.upsertWorkout(workout)
                return workout
            } catch {
                return await cache.workout(id: id)
            }
        }
        return await cache.workout(id: id)
    }

    /// The single in-progress workout, if any.
    func activeWorkout() async -> Workout? {
        if isDemo {
            return demo.activeWorkout()
        }
        let all = await service.fetchWorkouts()
        return all.first(where: { $0.isActive })
    }

    func loadExercises(workoutId: UUID) async -> [WorkoutExercise] {
        if isDemo { return demo.exercises(workoutId: workoutId) }
        return await service.fetchWorkoutExercises(workoutId: workoutId)
    }

    func loadSets(workoutExerciseIds: [UUID]) async -> [WorkoutSet] {
        if isDemo {
            return demo.sets(workoutExerciseIds: workoutExerciseIds)
        }
        return await service.fetchSets(workoutExerciseIds: workoutExerciseIds)
    }

    // MARK: - Workout lifecycle

    func startWorkout(name: String?, routineId: UUID?) async throws -> Workout {
        let workout = Workout(
            id: UUID(),
            ownerId: service.currentUserId,
            name: name,
            notes: nil,
            routineId: routineId,
            startedAt: Date(),
            endedAt: nil,
            durationSeconds: nil,
            totalVolume: nil,
            pausedAt: nil,
            pausedSeconds: 0
        )

        if isDemo {
            demo.insert(workout)
            return workout
        }

        await cache.upsertWorkout(workout)
        let payload = WorkoutInsert(
            id: workout.id,
            ownerId: workout.ownerId,
            name: name,
            routineId: routineId,
            startedAt: workout.startedAt,
            pausedSeconds: 0
        )

        if await isOnline() {
            let client = try requireClient()
            do {
                let saved: Workout = try await client
                    .from("workouts")
                    .insert(payload)
                    .select()
                    .single()
                    .execute()
                    .value
                await cache.upsertWorkout(saved)
                return saved
            } catch {
                await syncEngine.enqueue(.insertWorkout(payload))
                return workout
            }
        }

        await syncEngine.enqueue(.insertWorkout(payload))
        return workout
    }

    func setPaused(workout: Workout, paused: Bool) async throws {
        var updated = workout
        if paused {
            updated.pausedAt = Date()
        } else if let pausedAt = workout.pausedAt {
            updated.pausedSeconds += max(0, Int(Date().timeIntervalSince(pausedAt)))
            updated.pausedAt = nil
        }

        if isDemo {
            demo.replace(updated)
            return
        }

        await cache.upsertWorkout(updated)
        let payload = WorkoutPausePatch(pausedAt: updated.pausedAt, pausedSeconds: updated.pausedSeconds)
        if await isOnline() {
            let client = try requireClient()
            do {
                try await client.from("workouts").update(payload).eq("id", value: workout.id.uuidString).execute()
                return
            } catch {
                await syncEngine.enqueue(.updateWorkoutPause(workout.id, payload))
                return
            }
        }
        await syncEngine.enqueue(.updateWorkoutPause(workout.id, payload))
    }

    func updateWorkoutName(id: UUID, name: String) async throws {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }

        if isDemo {
            if var w = demo.workout(id: id) {
                w.name = trimmed
                demo.replace(w)
            }
            return
        }

        if var cached = await cache.workout(id: id) {
            cached.name = trimmed
            await cache.upsertWorkout(cached)
        }

        let payload = WorkoutNamePatch(name: trimmed)
        if await isOnline() {
            let client = try requireClient()
            do {
                try await client.from("workouts").update(payload).eq("id", value: id.uuidString).execute()
                return
            } catch {
                await syncEngine.enqueue(.updateWorkoutName(id, payload))
                return
            }
        }
        await syncEngine.enqueue(.updateWorkoutName(id, payload))
    }

    func finishWorkout(id: UUID, name: String?, notes: String?, durationSeconds: Int, totalVolume: Double) async throws {
        if isDemo {
            if var w = demo.workout(id: id) {
                w.name = name
                w.notes = notes
                w.endedAt = Date()
                w.durationSeconds = durationSeconds
                w.totalVolume = totalVolume
                demo.replace(w)
            }
            return
        }

        if var cached = await cache.workout(id: id) {
            cached.name = name
            cached.notes = notes
            cached.endedAt = Date()
            cached.durationSeconds = durationSeconds
            cached.totalVolume = totalVolume
            await cache.upsertWorkout(cached)
        }
        // Terminal event — make the finished state durable immediately rather
        // than waiting for the debounced write.
        await cache.flush()

        let payload = WorkoutFinishPatch(
            name: name,
            notes: notes,
            endedAt: Date(),
            durationSeconds: durationSeconds,
            totalVolume: totalVolume
        )

        if await isOnline() {
            let client = try requireClient()
            do {
                try await client.from("workouts").update(payload).eq("id", value: id.uuidString).execute()
                return
            } catch {
                await syncEngine.enqueue(.finishWorkout(id, payload))
                return
            }
        }
        await syncEngine.enqueue(.finishWorkout(id, payload))
    }

    func discardWorkout(id: UUID) async throws {
        if isDemo {
            demo.discard(id: id)
            return
        }

        await cache.deleteWorkout(id: id)
        await cache.flush() // terminal event — persist the deletion now
        if await isOnline() {
            let client = try requireClient()
            do {
                try await client.from("workouts").delete().eq("id", value: id.uuidString).execute()
                return
            } catch {
                await syncEngine.enqueue(.deleteWorkout(id))
                return
            }
        }
        await syncEngine.enqueue(.deleteWorkout(id))
    }

    // MARK: - Exercises within a workout

    func addExercise(
        workoutId: UUID,
        exerciseId: UUID,
        position: Int,
        syncImmediately: Bool = true
    ) async throws -> WorkoutExercise {
        let we = WorkoutExercise(id: UUID(), workoutId: workoutId, exerciseId: exerciseId, position: position, notes: nil)
        if isDemo {
            demo.addExercise(we, workoutId: workoutId)
            return we
        }

        await cache.upsertWorkoutExercise(we)
        let payload = WorkoutExerciseInsertPayload(id: we.id, workoutId: workoutId, exerciseId: exerciseId, position: position)
        guard syncImmediately else {
            await syncEngine.enqueue(.insertWorkoutExercise(payload))
            return we
        }
        if await isOnline() {
            let client = try requireClient()
            do {
                let saved: WorkoutExercise = try await client
                    .from("workout_exercises")
                    .insert(payload)
                    .select()
                    .single()
                    .execute()
                    .value
                await cache.upsertWorkoutExercise(saved)
                return saved
            } catch {
                await syncEngine.enqueue(.insertWorkoutExercise(payload))
                return we
            }
        }
        await syncEngine.enqueue(.insertWorkoutExercise(payload))
        return we
    }

    func deleteExercise(workoutId: UUID, workoutExerciseId: UUID) async throws {
        if isDemo {
            demo.deleteExercise(workoutId: workoutId, workoutExerciseId: workoutExerciseId)
            return
        }

        await cache.deleteWorkoutExercise(id: workoutExerciseId)
        if await isOnline() {
            let client = try requireClient()
            do {
                try await client.from("workout_exercises").delete().eq("id", value: workoutExerciseId.uuidString).execute()
                return
            } catch {
                await syncEngine.enqueue(.deleteWorkoutExercise(workoutExerciseId))
                return
            }
        }
        await syncEngine.enqueue(.deleteWorkoutExercise(workoutExerciseId))
    }

    // MARK: - Sets

    func addSet(
        workoutExerciseId: UUID,
        setIndex: Int,
        weight: Double?,
        reps: Int?,
        setType: SetType,
        syncImmediately: Bool = true
    ) async throws -> WorkoutSet {
        let set = WorkoutSet(
            id: UUID(),
            workoutExerciseId: workoutExerciseId,
            setIndex: setIndex,
            weight: weight,
            reps: reps,
            rpe: nil,
            setType: setType,
            completed: false
        )
        if isDemo {
            demo.addSet(set)
            return set
        }

        await cache.upsertSet(set)
        let payload = WorkoutSetInsert(
            id: set.id,
            workoutExerciseId: workoutExerciseId,
            setIndex: setIndex,
            weight: weight,
            reps: reps,
            setType: setType,
            completed: false
        )
        guard syncImmediately else {
            await syncEngine.enqueue(.insertWorkoutSet(payload))
            return set
        }
        if await isOnline() {
            let client = try requireClient()
            do {
                let saved: WorkoutSet = try await client
                    .from("workout_sets")
                    .insert(payload)
                    .select()
                    .single()
                    .execute()
                    .value
                await cache.upsertSet(saved)
                return saved
            } catch {
                await syncEngine.enqueue(.insertWorkoutSet(payload))
                return set
            }
        }
        await syncEngine.enqueue(.insertWorkoutSet(payload))
        return set
    }

    func updateSet(_ set: WorkoutSet) async throws {
        if isDemo {
            demo.updateSet(set)
            return
        }

        await cache.upsertSet(set)
        let payload = WorkoutSetPatch(
            weight: set.weight,
            reps: set.reps,
            rpe: set.rpe,
            setType: set.setType,
            completed: set.completed
        )
        if await isOnline() {
            let client = try requireClient()
            do {
                try await client.from("workout_sets").update(payload).eq("id", value: set.id.uuidString).execute()
                return
            } catch {
                await syncEngine.enqueue(.updateWorkoutSet(set.id, payload))
                return
            }
        }
        await syncEngine.enqueue(.updateWorkoutSet(set.id, payload))
    }

    func deleteSet(_ set: WorkoutSet) async throws {
        if isDemo {
            demo.deleteSet(set)
            return
        }

        await cache.deleteSet(id: set.id)
        if await isOnline() {
            let client = try requireClient()
            do {
                try await client.from("workout_sets").delete().eq("id", value: set.id.uuidString).execute()
                return
            } catch {
                await syncEngine.enqueue(.deleteWorkoutSet(set.id))
                return
            }
        }
        await syncEngine.enqueue(.deleteWorkoutSet(set.id))
    }

    // MARK: - Routine history

    /// Set weight/reps logged last time this routine was completed, keyed by exercise id.
    func previousSetValues(forRoutineId routineId: UUID) async -> [UUID: [PreviousSetValues]] {
        guard let last = await mostRecentCompletedWorkout(routineId: routineId) else { return [:] }
        return await previousSetValues(inWorkoutId: last.id)
    }

    /// Last logged sets for an exercise from any completed workout (most recent first).
    ///
    /// Routed through the batch implementation, which performs a single set fetch
    /// and matches in memory — this replaces the previous N+1 that did one
    /// `loadSets` round-trip per workout instance.
    func previousSetValues(forExerciseId exerciseId: UUID) async -> [PreviousSetValues]? {
        await previousSetValues(forExerciseIds: [exerciseId])[exerciseId]
    }

    /// Batch lookup — one fetch for workouts + sets, then match in memory.
    ///
    /// TODO(perf): this pulls the user's full completed-set history to find the
    /// most recent values per exercise. For large histories prefer a Postgres
    /// RPC returning only the last session per exercise, e.g.:
    ///
    ///   create or replace function last_set_values(p_exercise_ids uuid[])
    ///   returns table (exercise_id uuid, set_index int, weight numeric, reps int)
    ///   -- DISTINCT ON (we.exercise_id, s.set_index) ordered by w.ended_at desc
    ///   language sql stable security definer;
    ///
    /// Code-side fix (single-pass + cache) is in place; the RPC is the next step
    /// and is not required for correctness.
    func previousSetValues(forExerciseIds exerciseIds: [UUID]) async -> [UUID: [PreviousSetValues]] {
        let needed = Set(exerciseIds)
        guard !needed.isEmpty else { return [:] }

        if isDemo {
            var map: [UUID: [PreviousSetValues]] = [:]
            for id in exerciseIds {
                if let values = demoPreviousSetValues(forExerciseId: id) {
                    map[id] = values
                }
            }
            return map
        }

        async let workoutsTask = service.fetchWorkouts()
        async let instancesTask = cache.allWorkoutExercises()
        async let setsTask = service.fetchAllSets()

        let workouts = await workoutsTask.filter { !$0.isActive }
        let rank = Dictionary(uniqueKeysWithValues: workouts.map { ($0.id, $0.endedAt ?? $0.startedAt) })
        let instances = await instancesTask.filter { needed.contains($0.exerciseId) }
        let setsByWorkoutExercise = Dictionary(grouping: await setsTask, by: \.workoutExerciseId)

        var map: [UUID: [PreviousSetValues]] = [:]
        for exerciseId in exerciseIds {
            let sortedInstances = instances
                .filter { $0.exerciseId == exerciseId }
                .sorted { (rank[$0.workoutId] ?? .distantPast) > (rank[$1.workoutId] ?? .distantPast) }
            for instance in sortedInstances {
                let values = orderedSetValues(from: setsByWorkoutExercise[instance.id] ?? [])
                if Self.hasMeaningfulValues(values) {
                    map[exerciseId] = values
                    break
                }
            }
        }
        return map
    }

    private func demoPreviousSetValues(forExerciseId exerciseId: UUID) -> [PreviousSetValues]? {
        let completed = demo.completedWorkouts()
            .sorted { ($0.endedAt ?? $0.startedAt) > ($1.endedAt ?? $1.startedAt) }

        for workout in completed {
            let instances = demo.rawExercises(workoutId: workout.id).filter { $0.exerciseId == exerciseId }
            guard let instance = instances.first else { continue }
            let values = orderedSetValues(from: demo.rawSets(workoutExerciseId: instance.id))
            if Self.hasMeaningfulValues(values) {
                return values
            }
        }
        return nil
    }

    private func previousSetValues(inWorkoutId workoutId: UUID) async -> [UUID: [PreviousSetValues]] {
        let exercises = await loadExercises(workoutId: workoutId)
        guard !exercises.isEmpty else { return [:] }

        let sets = await loadSets(workoutExerciseIds: exercises.map(\.id))
        let grouped = Dictionary(grouping: sets, by: \.workoutExerciseId)
        var map: [UUID: [PreviousSetValues]] = [:]

        for we in exercises {
            let values = orderedSetValues(from: grouped[we.id] ?? [])
            if !values.isEmpty {
                map[we.exerciseId] = values
            }
        }
        return map
    }

    private func orderedSetValues(from sets: [WorkoutSet]) -> [PreviousSetValues] {
        sets
            .sorted { $0.setIndex < $1.setIndex }
            .map { PreviousSetValues(weight: $0.weight, reps: $0.reps) }
    }

    private static func hasMeaningfulValues(_ values: [PreviousSetValues]) -> Bool {
        values.contains { ($0.weight ?? 0) > 0 || ($0.reps ?? 0) > 0 }
    }

    private func mostRecentCompletedWorkout(routineId: UUID) async -> Workout? {
        let completed: [Workout]
        if isDemo {
            completed = demo.completedWorkouts().filter { $0.routineId == routineId }
        } else {
            completed = await service.fetchWorkouts().filter { !$0.isActive && $0.routineId == routineId }
        }
        return completed.max { lhs, rhs in
            (lhs.endedAt ?? lhs.startedAt) < (rhs.endedAt ?? rhs.startedAt)
        }
    }

    /// Most recent session volume (kg) per exercise, from workouts that started BEFORE the given date.
    /// Used by WorkoutHistoryView to show volume delta vs. the previous session.
    func previousVolume(forExerciseIds ids: [UUID], before date: Date) async -> [UUID: Double] {
        if isDemo { return [:] }
        let needed = Set(ids)
        guard !needed.isEmpty else { return [:] }

        async let workoutsTask = service.fetchWorkouts()
        async let instancesTask = cache.allWorkoutExercises()
        async let setsTask = service.fetchAllSets()

        let workouts = await workoutsTask.filter { !$0.isActive && $0.startedAt < date }
        let rank = Dictionary(uniqueKeysWithValues: workouts.map { ($0.id, $0.endedAt ?? $0.startedAt) })
        let validWorkoutIds = Set(workouts.map(\.id))

        let instances = (await instancesTask).filter {
            needed.contains($0.exerciseId) && validWorkoutIds.contains($0.workoutId)
        }
        let setsByWE = Dictionary(
            grouping: (await setsTask).filter { $0.completed && $0.setType != .warmup },
            by: \.workoutExerciseId
        )

        var result: [UUID: Double] = [:]
        for exerciseId in ids {
            let sorted = instances
                .filter { $0.exerciseId == exerciseId }
                .sorted { (rank[$0.workoutId] ?? .distantPast) > (rank[$1.workoutId] ?? .distantPast) }
            for instance in sorted {
                let vol = (setsByWE[instance.id] ?? [])
                    .reduce(0.0) { $0 + UnitsFormatter.setVolume(weight: $1.weight, reps: $1.reps) }
                if vol > 0 {
                    result[exerciseId] = vol
                    break
                }
            }
        }
        return result
    }

    // MARK: -

    private func requireClient() throws -> SupabaseClient {
        guard let client else { throw ExtrainError.notConfigured }
        return client
    }
}
