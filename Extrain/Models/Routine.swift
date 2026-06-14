//
//  Routine.swift
//  Extrain
//

import Foundation

struct Routine: Codable, Identifiable, Hashable, Sendable {
    var id: UUID
    var ownerId: UUID?
    var name: String
    var notes: String?
    var splitType: SplitType?
    var createdAt: Date?

    enum CodingKeys: String, CodingKey {
        case id
        case ownerId = "owner_id"
        case name
        case notes
        case splitType = "split_type"
        case createdAt = "created_at"
    }
}

struct RoutineExercise: Codable, Identifiable, Hashable, Sendable {
    var id: UUID
    var routineId: UUID
    var exerciseId: UUID
    var position: Int
    var targetSets: Int?
    var targetReps: Int?
    var targetWeight: Double?
    var restSeconds: Int?

    enum CodingKeys: String, CodingKey {
        case id
        case routineId = "routine_id"
        case exerciseId = "exercise_id"
        case position
        case targetSets = "target_sets"
        case targetReps = "target_reps"
        case targetWeight = "target_weight"
        case restSeconds = "rest_seconds"
    }
}

/// A routine exercise joined with its exercise definition (for display).
struct RoutineExerciseDetail: Identifiable, Hashable, Sendable {
    var routineExercise: RoutineExercise
    var exercise: Exercise
    var id: UUID { routineExercise.id }
}
