//
//  ExercisePreference.swift
//  Extrain
//

import Foundation

struct ExercisePreference: Codable, Hashable, Sendable {
    var ownerId: UUID
    var exerciseId: UUID
    var restSeconds: Int
    var displayName: String?
    var updatedAt: Date?

    enum CodingKeys: String, CodingKey {
        case ownerId = "owner_id"
        case exerciseId = "exercise_id"
        case restSeconds = "rest_seconds"
        case displayName = "display_name"
        case updatedAt = "updated_at"
    }
}

enum ExerciseRestDefaults {
    static let fallback = 90
}
