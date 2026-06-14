//
//  WorkoutSyncPayloads.swift
//  Extrain
//
//  Encodable payloads and offline mutation types — isolated from @Observable
//  repositories so Codable conformances are not main-actor bound (Swift 6).
//

import Foundation

struct PreviousSetValues: Sendable {
    var weight: Double?
    var reps: Int?
}

struct WorkoutInsert: Codable, Sendable {
    var id: UUID
    var ownerId: UUID?
    var name: String?
    var routineId: UUID?
    var startedAt: Date
    var pausedSeconds: Int

    enum CodingKeys: String, CodingKey {
        case id
        case ownerId = "owner_id"
        case name
        case routineId = "routine_id"
        case startedAt = "started_at"
        case pausedSeconds = "paused_seconds"
    }

    nonisolated func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(id, forKey: .id)
        try container.encode(ownerId, forKey: .ownerId)
        try container.encode(name, forKey: .name)
        try container.encode(routineId, forKey: .routineId)
        try container.encode(startedAt, forKey: .startedAt)
        try container.encode(pausedSeconds, forKey: .pausedSeconds)
    }
}

struct WorkoutPausePatch: Codable, Sendable {
    var pausedAt: Date?
    var pausedSeconds: Int

    enum CodingKeys: String, CodingKey {
        case pausedAt = "paused_at"
        case pausedSeconds = "paused_seconds"
    }

    // Explicit JSON `null` when un-pausing — see WorkoutRepository usage.
    nonisolated func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(pausedAt, forKey: .pausedAt)
        try container.encode(pausedSeconds, forKey: .pausedSeconds)
    }
}

struct WorkoutNamePatch: Codable, Sendable {
    var name: String

    enum CodingKeys: String, CodingKey {
        case name
    }

    nonisolated func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(name, forKey: .name)
    }
}

struct WorkoutFinishPatch: Codable, Sendable {
    var name: String?
    var notes: String?
    var endedAt: Date
    var durationSeconds: Int
    var totalVolume: Double

    enum CodingKeys: String, CodingKey {
        case name
        case notes
        case endedAt = "ended_at"
        case durationSeconds = "duration_seconds"
        case totalVolume = "total_volume"
    }

    nonisolated func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(name, forKey: .name)
        try container.encode(notes, forKey: .notes)
        try container.encode(endedAt, forKey: .endedAt)
        try container.encode(durationSeconds, forKey: .durationSeconds)
        try container.encode(totalVolume, forKey: .totalVolume)
    }
}

struct WorkoutExerciseInsertPayload: Codable, Sendable {
    var id: UUID
    var workoutId: UUID
    var exerciseId: UUID
    var position: Int

    enum CodingKeys: String, CodingKey {
        case id
        case workoutId = "workout_id"
        case exerciseId = "exercise_id"
        case position
    }

    nonisolated func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(id, forKey: .id)
        try container.encode(workoutId, forKey: .workoutId)
        try container.encode(exerciseId, forKey: .exerciseId)
        try container.encode(position, forKey: .position)
    }
}

struct WorkoutSetInsert: Codable, Sendable {
    var id: UUID
    var workoutExerciseId: UUID
    var setIndex: Int
    var weight: Double?
    var reps: Int?
    var setType: SetType
    var completed: Bool

    enum CodingKeys: String, CodingKey {
        case id
        case workoutExerciseId = "workout_exercise_id"
        case setIndex = "set_index"
        case weight
        case reps
        case setType = "set_type"
        case completed
    }

    nonisolated func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(id, forKey: .id)
        try container.encode(workoutExerciseId, forKey: .workoutExerciseId)
        try container.encode(setIndex, forKey: .setIndex)
        try container.encode(weight, forKey: .weight)
        try container.encode(reps, forKey: .reps)
        try container.encode(setType.rawValue, forKey: .setType)
        try container.encode(completed, forKey: .completed)
    }
}

struct WorkoutSetPatch: Codable, Sendable {
    var weight: Double?
    var reps: Int?
    var rpe: Double?
    var setType: SetType
    var completed: Bool

    enum CodingKeys: String, CodingKey {
        case weight
        case reps
        case rpe
        case setType = "set_type"
        case completed
    }

    nonisolated func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(weight, forKey: .weight)
        try container.encode(reps, forKey: .reps)
        try container.encode(rpe, forKey: .rpe)
        try container.encode(setType.rawValue, forKey: .setType)
        try container.encode(completed, forKey: .completed)
    }
}

enum OfflineMutation: Codable, Sendable {
    case insertWorkout(WorkoutInsert)
    case updateWorkoutPause(UUID, WorkoutPausePatch)
    case updateWorkoutName(UUID, WorkoutNamePatch)
    case finishWorkout(UUID, WorkoutFinishPatch)
    case deleteWorkout(UUID)
    case insertWorkoutExercise(WorkoutExerciseInsertPayload)
    case deleteWorkoutExercise(UUID)
    case insertWorkoutSet(WorkoutSetInsert)
    case updateWorkoutSet(UUID, WorkoutSetPatch)
    case deleteWorkoutSet(UUID)

    private enum CodingKeys: String, CodingKey {
        case type, workoutInsert, workoutId, pausePatch, namePatch, finishPatch
        case exercisePayload, workoutExerciseId, setInsert, setId, setPatch
    }

    private enum Kind: String, Codable {
        case insertWorkout, updateWorkoutPause, updateWorkoutName, finishWorkout, deleteWorkout
        case insertWorkoutExercise, deleteWorkoutExercise
        case insertWorkoutSet, updateWorkoutSet, deleteWorkoutSet
    }

    nonisolated init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        let kind = try container.decode(Kind.self, forKey: .type)
        switch kind {
        case .insertWorkout:
            self = .insertWorkout(try container.decode(WorkoutInsert.self, forKey: .workoutInsert))
        case .updateWorkoutPause:
            self = .updateWorkoutPause(
                try container.decode(UUID.self, forKey: .workoutId),
                try container.decode(WorkoutPausePatch.self, forKey: .pausePatch)
            )
        case .updateWorkoutName:
            self = .updateWorkoutName(
                try container.decode(UUID.self, forKey: .workoutId),
                try container.decode(WorkoutNamePatch.self, forKey: .namePatch)
            )
        case .finishWorkout:
            self = .finishWorkout(
                try container.decode(UUID.self, forKey: .workoutId),
                try container.decode(WorkoutFinishPatch.self, forKey: .finishPatch)
            )
        case .deleteWorkout:
            self = .deleteWorkout(try container.decode(UUID.self, forKey: .workoutId))
        case .insertWorkoutExercise:
            self = .insertWorkoutExercise(try container.decode(WorkoutExerciseInsertPayload.self, forKey: .exercisePayload))
        case .deleteWorkoutExercise:
            self = .deleteWorkoutExercise(try container.decode(UUID.self, forKey: .workoutExerciseId))
        case .insertWorkoutSet:
            self = .insertWorkoutSet(try container.decode(WorkoutSetInsert.self, forKey: .setInsert))
        case .updateWorkoutSet:
            self = .updateWorkoutSet(
                try container.decode(UUID.self, forKey: .setId),
                try container.decode(WorkoutSetPatch.self, forKey: .setPatch)
            )
        case .deleteWorkoutSet:
            self = .deleteWorkoutSet(try container.decode(UUID.self, forKey: .setId))
        }
    }

    nonisolated func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        switch self {
        case .insertWorkout(let payload):
            try container.encode(Kind.insertWorkout, forKey: .type)
            try container.encode(payload, forKey: .workoutInsert)
        case .updateWorkoutPause(let id, let patch):
            try container.encode(Kind.updateWorkoutPause, forKey: .type)
            try container.encode(id, forKey: .workoutId)
            try container.encode(patch, forKey: .pausePatch)
        case .updateWorkoutName(let id, let patch):
            try container.encode(Kind.updateWorkoutName, forKey: .type)
            try container.encode(id, forKey: .workoutId)
            try container.encode(patch, forKey: .namePatch)
        case .finishWorkout(let id, let patch):
            try container.encode(Kind.finishWorkout, forKey: .type)
            try container.encode(id, forKey: .workoutId)
            try container.encode(patch, forKey: .finishPatch)
        case .deleteWorkout(let id):
            try container.encode(Kind.deleteWorkout, forKey: .type)
            try container.encode(id, forKey: .workoutId)
        case .insertWorkoutExercise(let payload):
            try container.encode(Kind.insertWorkoutExercise, forKey: .type)
            try container.encode(payload, forKey: .exercisePayload)
        case .deleteWorkoutExercise(let id):
            try container.encode(Kind.deleteWorkoutExercise, forKey: .type)
            try container.encode(id, forKey: .workoutExerciseId)
        case .insertWorkoutSet(let payload):
            try container.encode(Kind.insertWorkoutSet, forKey: .type)
            try container.encode(payload, forKey: .setInsert)
        case .updateWorkoutSet(let id, let patch):
            try container.encode(Kind.updateWorkoutSet, forKey: .type)
            try container.encode(id, forKey: .setId)
            try container.encode(patch, forKey: .setPatch)
        case .deleteWorkoutSet(let id):
            try container.encode(Kind.deleteWorkoutSet, forKey: .type)
            try container.encode(id, forKey: .setId)
        }
    }
}
