//
//  BodyMeasurement.swift
//  Extrain
//

import Foundation

struct BodyMeasurement: Codable, Identifiable, Hashable, Sendable {
    var id: UUID
    var ownerId: UUID?
    var weight: Double?
    var bodyFat: Double?
    var notes: String?
    var measuredAt: Date

    enum CodingKeys: String, CodingKey {
        case id
        case ownerId = "owner_id"
        case weight
        case bodyFat = "body_fat"
        case notes
        case measuredAt = "measured_at"
    }
}
