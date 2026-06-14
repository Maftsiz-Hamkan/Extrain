//
//  Profile.swift
//  Extrain
//

import Foundation

struct Profile: Codable, Identifiable, Hashable, Sendable {
    var id: UUID
    var displayName: String?
    var units: Units
    var goal: Goal?
    var experience: Experience?
    var daysPerWeek: Int?
    var equipment: [String]?
    var bodyWeight: Double?
    var height: Double?
    var age: Int?
    var dailyCalorieGoal: Int?
    /// 1 = Sunday … 7 = Saturday. Nil → device calendar default.
    var weekStartDay: WeekStartDay?
    var onboarded: Bool

    enum CodingKeys: String, CodingKey {
        case id
        case displayName = "display_name"
        case units
        case goal
        case experience
        case daysPerWeek = "days_per_week"
        case equipment
        case bodyWeight = "body_weight"
        case height
        case age
        case dailyCalorieGoal = "daily_calorie_goal"
        case weekStartDay = "week_start_day"
        case onboarded
    }

    var firstName: String {
        guard let name = displayName?.trimmingCharacters(in: .whitespaces), !name.isEmpty else {
            return "there"
        }
        return name.split(separator: " ").first.map(String.init) ?? name
    }

    var initial: String {
        let name = displayName?.trimmingCharacters(in: .whitespaces) ?? ""
        return String(name.first ?? "E").uppercased()
    }
}
