//
//  DemoData.swift
//  Extrain
//
//  A small built-in exercise catalog so the app is explorable in demo mode
//  (when Supabase isn't configured).
//

import Foundation

enum DemoData {
    static let exercises: [Exercise] = [
        ex("Barbell Bench Press", .chest, "Barbell"),
        ex("Incline Dumbbell Press", .chest, "Dumbbell"),
        ex("Push-Up", .chest, "Bodyweight"),
        ex("Pull-Up", .back, "Bodyweight"),
        ex("Barbell Row", .back, "Barbell"),
        ex("Lat Pulldown", .back, "Cable"),
        ex("Overhead Press", .shoulders, "Barbell"),
        ex("Lateral Raise", .shoulders, "Dumbbell"),
        ex("Back Squat", .legs, "Barbell"),
        ex("Romanian Deadlift", .legs, "Barbell"),
        ex("Leg Press", .legs, "Machine"),
        ex("Barbell Curl", .biceps, "Barbell"),
        ex("Hammer Curl", .biceps, "Dumbbell"),
        ex("Triceps Pushdown", .triceps, "Cable"),
        ex("Plank", .core, "Bodyweight"),
        ex("Hip Thrust", .glutes, "Barbell"),
        ex("Deadlift", .full_body, "Barbell"),
        ex("Running", .cardio, "Bodyweight")
    ]

    private static func ex(_ name: String, _ group: MuscleGroup, _ equipment: String) -> Exercise {
        // Deterministic UUID derived from the name so demo ids are stable.
        let id = UUID(uuidString: deterministicUUID(name)) ?? UUID()
        return Exercise(
            id: id,
            name: name,
            muscleGroup: group,
            equipment: equipment,
            instructions: "Demo exercise. Connect Supabase to manage your own catalog.",
            isSystem: true,
            ownerId: nil,
            createdAt: nil
        )
    }

    private static func deterministicUUID(_ seed: String) -> String {
        var hash = UInt64(5381)
        for byte in seed.utf8 { hash = (hash &* 33) ^ UInt64(byte) }
        let hex = String(format: "%016llx", hash)
        // Build a valid-looking UUID string from the hash.
        let padded = (hex + hex).prefix(32)
        let s = Array(padded)
        return "\(String(s[0..<8]))-\(String(s[8..<12]))-\(String(s[12..<16]))-\(String(s[16..<20]))-\(String(s[20..<32]))"
    }
}
