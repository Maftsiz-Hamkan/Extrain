//
//  WorkoutExercise.swift
//  Extrain
//

import Foundation

struct WorkoutExercise: Codable, Identifiable, Hashable, Sendable {
    var id: UUID
    var workoutId: UUID
    var exerciseId: UUID
    var position: Int
    var notes: String?

    enum CodingKeys: String, CodingKey {
        case id
        case workoutId = "workout_id"
        case exerciseId = "exercise_id"
        case position
        case notes
    }
}

struct WorkoutSet: Codable, Identifiable, Hashable, Sendable {
    var id: UUID
    var workoutExerciseId: UUID
    var setIndex: Int
    var weight: Double?
    var reps: Int?
    var rpe: Double?
    var setType: SetType
    var completed: Bool

    enum CodingKeys: String, CodingKey {
        case id
        case workoutExerciseId = "workout_exercise_id"
        case setIndex = "set_index"
        case weight
        case reps
        case rpe
        case setType = "set_type"
        case completed
    }

    var volume: Double {
        guard completed, setType != .warmup else { return 0 }
        return UnitsFormatter.setVolume(weight: weight, reps: reps)
    }
}

/// In-memory composite used to drive the live workout UI.
struct LiveExercise: Identifiable, Hashable, Sendable {
    var workoutExercise: WorkoutExercise
    var exercise: Exercise
    var sets: [WorkoutSet]
    /// Default rest after completing a set in this exercise (seconds).
    var restSeconds: Int = 90
    /// Set ids auto-filled from set 1 — shown in muted styling until edited.
    var suggestedSetIds: Set<UUID> = []

    var id: UUID { workoutExercise.id }
}
