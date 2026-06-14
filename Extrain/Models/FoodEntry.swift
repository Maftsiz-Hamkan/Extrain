//
//  FoodEntry.swift
//  Extrain
//

import Foundation

struct FoodEntry: Codable, Identifiable, Hashable, Sendable {
    var id: UUID
    var ownerId: UUID?
    var meal: Meal
    var name: String
    var quantity: String?
    var calories: Int
    var protein: Double?
    var carbs: Double?
    var fat: Double?
    var consumedAt: Date

    enum CodingKeys: String, CodingKey {
        case id
        case ownerId = "owner_id"
        case meal
        case name
        case quantity
        case calories
        case protein = "protein_g"
        case carbs = "carbs_g"
        case fat = "fat_g"
        case consumedAt = "consumed_at"
    }

    /// True when at least one macro is recorded.
    var hasMacros: Bool { protein != nil || carbs != nil || fat != nil }
}

/// One calendar day with logged food, for the nutrition diary list.
struct FoodDiaryDay: Identifiable, Hashable, Sendable {
    var date: Date
    var totalCalories: Int
    var entryCount: Int

    var id: Date { date }
}
