//
//  WorkoutStats.swift
//  Extrain
//
//  Pure functions to derive dashboard metrics from completed workouts.
//

import Foundation

struct WorkoutStats {
    var totalWorkouts: Int = 0
    var totalVolumeKg: Double = 0
    var avgDurationSeconds: Int = 0
    var currentStreakDays: Int = 0
    var thisWeekCount: Int = 0
    var thisWeekVolumeKg: Double = 0
    var thisMonthCount: Int = 0
    var thisMonthVolumeKg: Double = 0
    var lastWorkout: Workout?

    /// Build stats from the user's completed workouts.
    static func make(from workouts: [Workout], calendar: Calendar = .current, now: Date = Date()) -> WorkoutStats {
        let completed = workouts.filter { !$0.isActive }
        var stats = WorkoutStats()
        stats.totalWorkouts = completed.count
        stats.totalVolumeKg = UnitsFormatter.roundStoredKg(
            completed.reduce(0) { $0 + ($1.totalVolume ?? 0) }
        )

        let durations = completed.compactMap { $0.durationSeconds }.filter { $0 > 0 }
        if !durations.isEmpty {
            stats.avgDurationSeconds = durations.reduce(0, +) / durations.count
        }

        stats.lastWorkout = completed.max(by: { $0.startedAt < $1.startedAt })

        // This week (using the calendar's week definition).
        if let weekInterval = calendar.dateInterval(of: .weekOfYear, for: now) {
            let weekWorkouts = completed.filter { weekInterval.contains($0.startedAt) }
            stats.thisWeekCount = weekWorkouts.count
            stats.thisWeekVolumeKg = UnitsFormatter.roundStoredKg(
                weekWorkouts.reduce(0) { $0 + ($1.totalVolume ?? 0) }
            )
        }

        if let monthInterval = calendar.dateInterval(of: .month, for: now) {
            let monthWorkouts = completed.filter { monthInterval.contains($0.startedAt) }
            stats.thisMonthCount = monthWorkouts.count
            stats.thisMonthVolumeKg = UnitsFormatter.roundStoredKg(
                monthWorkouts.reduce(0) { $0 + ($1.totalVolume ?? 0) }
            )
        }

        stats.currentStreakDays = streak(from: completed, calendar: calendar, now: now)
        return stats
    }

    /// Consecutive days (ending today or yesterday) that have a workout.
    private static func streak(from workouts: [Workout], calendar: Calendar, now: Date) -> Int {
        let days = Set(workouts.map { calendar.startOfDay(for: $0.startedAt) })
        guard !days.isEmpty else { return 0 }

        var streak = 0
        var cursor = calendar.startOfDay(for: now)

        // Allow the streak to count if the most recent workout was today or yesterday.
        if !days.contains(cursor) {
            guard let yesterday = calendar.date(byAdding: .day, value: -1, to: cursor),
                  days.contains(yesterday) else { return 0 }
            cursor = yesterday
        }

        while days.contains(cursor) {
            streak += 1
            guard let prev = calendar.date(byAdding: .day, value: -1, to: cursor) else { break }
            cursor = prev
        }
        return streak
    }
}

/// Compact volume label in the user's units (e.g. "32.5 kg", "1.25k lbs").
enum VolumeFormatter {
    static func display(_ kg: Double, units: Units) -> String {
        UnitsFormatter.displayVolume(kg, units: units)
    }
}
