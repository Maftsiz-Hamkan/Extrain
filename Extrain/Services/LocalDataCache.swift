//
//  LocalDataCache.swift
//  Extrain
//
//  On-device snapshot of workout data for offline reads and optimistic writes.
//

import Foundation

struct CachedUserData: Codable, Sendable {
    var workouts: [Workout]
    var workoutExercises: [WorkoutExercise]
    var workoutSets: [WorkoutSet]
    var exercises: [Exercise]
    var updatedAt: Date

    nonisolated init(
        workouts: [Workout] = [],
        workoutExercises: [WorkoutExercise] = [],
        workoutSets: [WorkoutSet] = [],
        exercises: [Exercise] = [],
        updatedAt: Date = .now
    ) {
        self.workouts = workouts
        self.workoutExercises = workoutExercises
        self.workoutSets = workoutSets
        self.exercises = exercises
        self.updatedAt = updatedAt
    }

    private enum CodingKeys: String, CodingKey {
        case workouts, workoutExercises, workoutSets, exercises, updatedAt
    }

    nonisolated init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        workouts = try container.decode([Workout].self, forKey: .workouts)
        workoutExercises = try container.decode([WorkoutExercise].self, forKey: .workoutExercises)
        workoutSets = try container.decode([WorkoutSet].self, forKey: .workoutSets)
        exercises = try container.decode([Exercise].self, forKey: .exercises)
        updatedAt = try container.decode(Date.self, forKey: .updatedAt)
    }

    nonisolated func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(workouts, forKey: .workouts)
        try container.encode(workoutExercises, forKey: .workoutExercises)
        try container.encode(workoutSets, forKey: .workoutSets)
        try container.encode(exercises, forKey: .exercises)
        try container.encode(updatedAt, forKey: .updatedAt)
    }
}

actor LocalDataCache {

    private var data = CachedUserData()
    private var userId: UUID?

    func setUserId(_ id: UUID?) {
        guard userId != id else { return }
        userId = id
        data = loadFromDisk() ?? CachedUserData()
    }

    func clear() {
        data = CachedUserData()
        userId = nil
        try? FileManager.default.removeItem(at: cacheFileURL(for: nil))
    }

    // MARK: - Bulk refresh (after successful remote fetch)

    func replaceWorkouts(_ workouts: [Workout]) {
        data.workouts = workouts
        persist()
    }

    func replaceWorkoutExercises(_ items: [WorkoutExercise]) {
        data.workoutExercises = items
        persist()
    }

    func replaceWorkoutSets(_ sets: [WorkoutSet]) {
        data.workoutSets = sets
        persist()
    }

    func replaceExercises(_ exercises: [Exercise]) {
        data.exercises = exercises
        persist()
    }

    // MARK: - Reads

    func workouts() -> [Workout] {
        data.workouts.sorted { $0.startedAt > $1.startedAt }
    }

    func workout(id: UUID) -> Workout? {
        data.workouts.first { $0.id == id }
    }

    func workoutExercises(workoutId: UUID) -> [WorkoutExercise] {
        data.workoutExercises
            .filter { $0.workoutId == workoutId }
            .sorted { $0.position < $1.position }
    }

    func workoutExercises(exerciseId: UUID) -> [WorkoutExercise] {
        data.workoutExercises.filter { $0.exerciseId == exerciseId }
    }

    func allWorkoutExercises() -> [WorkoutExercise] {
        data.workoutExercises
    }

    func sets(workoutExerciseIds: [UUID]) -> [WorkoutSet] {
        guard !workoutExerciseIds.isEmpty else { return [] }
        let ids = Set(workoutExerciseIds)
        return data.workoutSets
            .filter { ids.contains($0.workoutExerciseId) }
            .sorted { $0.setIndex < $1.setIndex }
    }

    func allCompletedSets() -> [WorkoutSet] {
        data.workoutSets.filter(\.completed)
    }

    func exercises() -> [Exercise] {
        data.exercises.sorted { $0.name < $1.name }
    }

    // MARK: - Incremental writes (optimistic / offline)

    func upsertWorkout(_ workout: Workout) {
        if let index = data.workouts.firstIndex(where: { $0.id == workout.id }) {
            data.workouts[index] = workout
        } else {
            data.workouts.append(workout)
        }
        persist()
    }

    func deleteWorkout(id: UUID) {
        let weIds = data.workoutExercises.filter { $0.workoutId == id }.map(\.id)
        data.workouts.removeAll { $0.id == id }
        data.workoutExercises.removeAll { $0.workoutId == id }
        data.workoutSets.removeAll { weIds.contains($0.workoutExerciseId) }
        persist()
    }

    func upsertWorkoutExercise(_ item: WorkoutExercise) {
        if let index = data.workoutExercises.firstIndex(where: { $0.id == item.id }) {
            data.workoutExercises[index] = item
        } else {
            data.workoutExercises.append(item)
        }
        persist()
    }

    func deleteWorkoutExercise(id: UUID) {
        data.workoutExercises.removeAll { $0.id == id }
        data.workoutSets.removeAll { $0.workoutExerciseId == id }
        persist()
    }

    func upsertSet(_ set: WorkoutSet) {
        if let index = data.workoutSets.firstIndex(where: { $0.id == set.id }) {
            data.workoutSets[index] = set
        } else {
            data.workoutSets.append(set)
        }
        persist()
    }

    func deleteSet(id: UUID) {
        data.workoutSets.removeAll { $0.id == id }
        persist()
    }

    func upsertExercise(_ exercise: Exercise) {
        if let index = data.exercises.firstIndex(where: { $0.id == exercise.id }) {
            data.exercises[index] = exercise
        } else {
            data.exercises.append(exercise)
        }
        persist()
    }

    // MARK: - Disk

    private func cacheFileURL(for user: UUID?) -> URL {
        let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first!
        let dir = base.appendingPathComponent("ExtrainCache", isDirectory: true)
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        let name = user.map { $0.uuidString } ?? "guest"
        return dir.appendingPathComponent("\(name).json")
    }

    private func loadFromDisk() -> CachedUserData? {
        guard let userId else { return nil }
        let url = cacheFileURL(for: userId)
        guard let raw = try? Data(contentsOf: url) else { return nil }
        return Self.decodeSnapshot(from: raw)
    }

    private func persist() {
        guard let userId else { return }
        data.updatedAt = Date()
        let url = cacheFileURL(for: userId)
        guard let raw = Self.encodeSnapshot(data) else { return }
        try? raw.write(to: url, options: .atomic)
    }

    private nonisolated static func encodeSnapshot(_ snapshot: CachedUserData) -> Data? {
        try? JSONEncoder().encode(snapshot)
    }

    private nonisolated static func decodeSnapshot(from data: Data) -> CachedUserData? {
        try? JSONDecoder().decode(CachedUserData.self, from: data)
    }
}
