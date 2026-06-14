//
//  Exercise.swift
//  Extrain
//

import Foundation

struct Exercise: Codable, Identifiable, Hashable, Sendable {
    var id: UUID
    var name: String
    var muscleGroup: MuscleGroup
    var equipment: String?
    var instructions: String?
    var isSystem: Bool
    var ownerId: UUID?
    var createdAt: Date?

    enum CodingKeys: String, CodingKey {
        case id
        case name
        case muscleGroup = "muscle_group"
        case equipment
        case instructions
        case isSystem = "is_system"
        case ownerId = "owner_id"
        case createdAt = "created_at"
    }
}
