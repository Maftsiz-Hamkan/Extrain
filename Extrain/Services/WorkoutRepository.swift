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

    // In-memory store for demo mode (no Supabase configured).
    private var memWorkouts: [UUID: Workout] = [:]
    private var memExercises: [UUID: [WorkoutExercise]] = [:]   // keyed by workout id
    private var memSets: [UUID: [WorkoutSet]] = [:]             // keyed by workout_exercise id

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
        if isDemo { return memWorkouts[id] }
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
            return memWorkouts.values.first(where: { $0.isActive })
        }
        let all = await service.fetchWorkouts()
        return all.first(where: { $0.isActive })
    }

    func loadExercises(workoutId: UUID) async -> [WorkoutExercise] {
        if isDemo { return (memExercises[workoutId] ?? []).sorted { $0.position < $1.position } }
        return await service.fetchWorkoutExercises(workoutId: workoutId)
    }

    func loadSets(workoutExerciseIds: [UUID]) async -> [WorkoutSet] {
        if isDemo {
            return workoutExerciseIds.flatMap { memSets[$0] ?? [] }.sorted { $0.setIndex < $1.setIndex }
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
            memWorkouts[workout.id] = workout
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
            memWorkouts[workout.id] = updated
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
            if var w = memWorkouts[id] {
                w.name = trimmed
                memWorkouts[id] = w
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
            if var w = memWorkouts[id] {
                w.name = name
                w.notes = notes
                w.endedAt = Date()
                w.durationSeconds = durationSeconds
                w.totalVolume = totalVolume
                memWorkouts[id] = w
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
            for we in memExercises[id] ?? [] { memSets[we.id] = nil }
            memExercises[id] = nil
            memWorkouts[id] = nil
            return
        }

        await cache.deleteWorkout(id: id)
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
            memExercises[workoutId, default: []].append(we)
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
            memExercises[workoutId]?.removeAll { $0.id == workoutExerciseId }
            memSets[workoutExerciseId] = nil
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
            memSets[workoutExerciseId, default: []].append(set)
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
            if let idx = memSets[set.workoutExerciseId]?.firstIndex(where: { $0.id == set.id }) {
                memSets[set.workoutExerciseId]?[idx] = set
            }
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
            memSets[set.workoutExerciseId]?.removeAll { $0.id == set.id }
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
    func previousSetValues(forExerciseId exerciseId: UUID) async -> [PreviousSetValues]? {
        if isDemo {
            return demoPreviousSetValues(forExerciseId: exerciseId)
        }

        let instances = await service.fetchWorkoutExercises(exerciseId: exerciseId)
        guard !instances.isEmpty else { return nil }

        let workouts = await service.fetchWorkouts().filter { !$0.isActive }
        let workoutRank = Dictionary(
            uniqueKeysWithValues: workouts.map { ($0.id, $0.endedAt ?? $0.startedAt) }
        )

        let sortedInstances = instances.sorted { lhs, rhs in
            let left = workoutRank[lhs.workoutId] ?? .distantPast
            let right = workoutRank[rhs.workoutId] ?? .distantPast
            return left > right
        }

        for instance in sortedInstances {
            guard workouts.contains(where: { $0.id == instance.workoutId }) else { continue }
            let sets = await loadSets(workoutExerciseIds: [instance.id])
            let values = orderedSetValues(from: sets)
            if Self.hasMeaningfulValues(values) {
                return values
            }
        }
        return nil
    }

    /// Batch lookup — one fetch for workouts + sets, then match in memory.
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
        let completed = memWorkouts.values
            .filter { !$0.isActive }
            .sorted { ($0.endedAt ?? $0.startedAt) > ($1.endedAt ?? $1.startedAt) }

        for workout in completed {
            let instances = (memExercises[workout.id] ?? []).filter { $0.exerciseId == exerciseId }
            guard let instance = instances.first else { continue }
            let values = orderedSetValues(from: memSets[instance.id] ?? [])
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
            completed = memWorkouts.values.filter { !$0.isActive && $0.routineId == routineId }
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
