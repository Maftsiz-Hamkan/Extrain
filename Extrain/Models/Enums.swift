//
//  Enums.swift
//  Extrain
//
//  Domain enums. Raw values match the Postgres enum labels exactly.
//

import Foundation
import SwiftUI

enum Units: String, Codable, CaseIterable, Identifiable, Sendable {
    case kg
    case lbs
    var id: String { rawValue }
    var label: String { rawValue }
}

enum Goal: String, Codable, CaseIterable, Identifiable, Sendable {
    case lose_fat
    case build_muscle
    case get_stronger
    case maintain

    var id: String { rawValue }
    var label: String {
        switch self {
        case .lose_fat: return "Lose Fat"
        case .build_muscle: return "Build Muscle"
        case .get_stronger: return "Get Stronger"
        case .maintain: return "Maintain"
        }
    }
}

enum Experience: String, Codable, CaseIterable, Identifiable, Sendable {
    case beginner
    case intermediate
    case advanced

    var id: String { rawValue }
    var label: String { rawValue.capitalized }
}

enum SplitType: String, Codable, CaseIterable, Identifiable, Sendable {
    // Database-compatible cases
    case full_body
    case upper_lower
    case push_pull_legs
    case custom
    
    // Additional cases for Smart Planner
    case push
    case pull
    case legs
    case upperBody
    case lowerBody
    case chest
    case back
    case shoulders
    case arms
    case core

    var id: String { rawValue }
    var label: String {
        switch self {
        case .full_body: return "Full Body"
        case .upper_lower: return "Upper / Lower"
        case .push_pull_legs: return "Push Pull Legs"
        case .custom: return "Custom"
        case .push: return "Push"
        case .pull: return "Pull"
        case .legs: return "Legs"
        case .upperBody: return "Upper Body"
        case .lowerBody: return "Lower Body"
        case .chest: return "Chest"
        case .back: return "Back"
        case .shoulders: return "Shoulders"
        case .arms: return "Arms"
        case .core: return "Core"
        }
    }
}

enum Meal: String, Codable, CaseIterable, Identifiable, Sendable {
    case breakfast
    case lunch
    case dinner
    case snack

    var id: String { rawValue }
    var label: String { rawValue.capitalized }
    var systemImage: String {
        switch self {
        case .breakfast: return "sunrise.fill"
        case .lunch: return "sun.max.fill"
        case .dinner: return "moon.fill"
        case .snack: return "carrot.fill"
        }
    }
    var sortOrder: Int {
        switch self {
        case .breakfast: return 0
        case .lunch: return 1
        case .dinner: return 2
        case .snack: return 3
        }
    }
}

enum SetType: String, Codable, CaseIterable, Identifiable, Sendable {
    case normal
    case warmup
    case drop
    case failure

    var id: String { rawValue }
    var short: String {
        switch self {
        case .normal: return "—"
        case .warmup: return "W"
        case .drop: return "D"
        case .failure: return "F"
        }
    }
    var label: String { rawValue.capitalized }
}

enum MuscleGroup: String, Codable, CaseIterable, Identifiable, Sendable {
    case chest
    case back
    case shoulders
    case legs
    case biceps
    case triceps
    case core
    case glutes
    case full_body
    case cardio

    var id: String { rawValue }
    var label: String {
        switch self {
        case .full_body: return "Full Body"
        default: return rawValue.capitalized
        }
    }
    var systemImage: String {
        switch self {
        case .chest: return "figure.arms.open"
        case .back: return "figure.strengthtraining.functional"
        case .shoulders: return "figure.boxing"
        case .legs: return "figure.walk"
        case .biceps, .triceps: return "dumbbell.fill"
        case .core: return "figure.core.training"
        case .glutes: return "figure.cross.training"
        case .full_body: return "figure.mixed.cardio"
        case .cardio: return "heart.fill"
        }
    }
    var color: Color {
        switch self {
        case .chest: return .red
        case .back: return .blue
        case .shoulders: return .orange
        case .legs: return .purple
        case .biceps: return .cyan
        case .triceps: return .mint
        case .core: return .yellow
        case .glutes: return .pink
        case .full_body: return .indigo
        case .cardio: return .green
        }
    }
}
