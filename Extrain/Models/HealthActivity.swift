//
//  HealthActivity.swift
//  Extrain
//

import Foundation

/// A workout sample read from Apple Health (not an ExTrain logged workout).
struct HealthActivity: Identifiable, Sendable, Hashable {
    let id: UUID
    let title: String
    let systemImage: String
    let startDate: Date
    let endDate: Date
    let durationSeconds: Int
    let caloriesKcal: Double?
    let distanceMeters: Double?
    let sourceName: String?

    var formattedDuration: String {
        UnitsFormatter.compactDuration(durationSeconds)
    }

    var formattedCalories: String? {
        guard let caloriesKcal, caloriesKcal > 0 else { return nil }
        return "\(UnitsFormatter.trimmedNumber(caloriesKcal, maxFractionDigits: 0)) kcal"
    }

    var formattedDistance: String? {
        guard let distanceMeters, distanceMeters > 0 else { return nil }
        if distanceMeters >= 1000 {
            let km = distanceMeters / 1000
            return "\(UnitsFormatter.trimmedNumber(km, maxFractionDigits: 2)) km"
        }
        return "\(UnitsFormatter.trimmedNumber(distanceMeters, maxFractionDigits: 0)) m"
    }
}
