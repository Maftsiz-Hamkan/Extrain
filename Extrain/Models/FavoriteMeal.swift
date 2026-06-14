//
//  FavoriteMeal.swift
//  Extrain
//

import Foundation

/// Saved meal template for quick logging (not a daily food entry).
struct FavoriteMeal: Codable, Identifiable, Hashable, Sendable {
    var id: UUID
    var ownerId: UUID?
    var name: String
    var quantity: String?
    var calories: Int
    var protein: Double?
    var carbs: Double?
    var fat: Double?
    var sortOrder: Int
    var createdAt: Date?

    enum CodingKeys: String, CodingKey {
        case id
        case ownerId = "owner_id"
        case name
        case quantity
        case calories
        case protein = "protein_g"
        case carbs = "carbs_g"
        case fat = "fat_g"
        case sortOrder = "sort_order"
        case createdAt = "created_at"
    }

    var hasMacros: Bool { protein != nil || carbs != nil || fat != nil }
}
