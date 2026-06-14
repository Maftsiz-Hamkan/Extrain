//
//  Workout.swift
//  Extrain
//

import Foundation

struct Workout: Codable, Identifiable, Hashable, Sendable {
    var id: UUID
    var ownerId: UUID?
    var name: String?
    var notes: String?
    var routineId: UUID?
    var startedAt: Date
    var endedAt: Date?
    var durationSeconds: Int?
    var totalVolume: Double?
    var pausedAt: Date?
    var pausedSeconds: Int

    enum CodingKeys: String, CodingKey {
        case id
        case ownerId = "owner_id"
        case name
        case notes
        case routineId = "routine_id"
        case startedAt = "started_at"
        case endedAt = "ended_at"
        case durationSeconds = "duration_seconds"
        case totalVolume = "total_volume"
        case pausedAt = "paused_at"
        case pausedSeconds = "paused_seconds"
    }

    var isActive: Bool { endedAt == nil }
    var displayName: String {
        if let name, !name.trimmingCharacters(in: .whitespaces).isEmpty { return name }
        return "Workout"
    }

    /// Default label when the user has not named a session yet.
    static func suggestedName(startedAt: Date = Date()) -> String {
        startedAt.formatted(.dateTime.weekday(.wide).month(.abbreviated).day())
    }
}
