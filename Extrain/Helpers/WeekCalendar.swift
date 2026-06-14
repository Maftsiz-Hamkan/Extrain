//
//  WeekCalendar.swift
//  Extrain
//
//  Week boundaries for nutrition totals. Respects the user's chosen week-start
//  day from their profile (defaults to the device calendar).
//

import Foundation

/// Matches `Calendar.Component.weekday` (1 = Sunday … 7 = Saturday).
enum WeekStartDay: Int, Codable, CaseIterable, Identifiable, Sendable {
    case sunday = 1
    case monday = 2
    case tuesday = 3
    case wednesday = 4
    case thursday = 5
    case friday = 6
    case saturday = 7

    var id: Int { rawValue }

    var label: String {
        switch self {
        case .sunday: return "Sunday"
        case .monday: return "Monday"
        case .tuesday: return "Tuesday"
        case .wednesday: return "Wednesday"
        case .thursday: return "Thursday"
        case .friday: return "Friday"
        case .saturday: return "Saturday"
        }
    }

    var shortLabel: String {
        switch self {
        case .sunday: return "Sun"
        case .monday: return "Mon"
        case .tuesday: return "Tue"
        case .wednesday: return "Wed"
        case .thursday: return "Thu"
        case .friday: return "Fri"
        case .saturday: return "Sat"
        }
    }

    static var deviceDefault: WeekStartDay {
        WeekStartDay(rawValue: Calendar.current.firstWeekday) ?? .monday
    }
}

enum WeekCalendar {

    /// Resolved week-start for a profile (or device default when unset).
    static func weekStart(for profile: Profile?) -> WeekStartDay {
        profile?.weekStartDay ?? .deviceDefault
    }

    static func calendar(weekStartsOn: WeekStartDay) -> Calendar {
        var cal = Calendar.current
        cal.firstWeekday = weekStartsOn.rawValue
        return cal
    }

    /// Inclusive start and exclusive end of the week containing `date`.
    static func weekBounds(
        containing date: Date = .now,
        weekStartsOn: WeekStartDay
    ) -> (start: Date, end: Date) {
        let cal = calendar(weekStartsOn: weekStartsOn)
        let start = cal.startOfDay(for: cal.dateInterval(of: .weekOfYear, for: date)?.start ?? date)
        let end = cal.date(byAdding: .day, value: 7, to: start) ?? start
        return (start, end)
    }

    static func weeklyCalorieGoal(dailyGoal: Int?) -> Int {
        max(0, (dailyGoal ?? 2200) * 7)
    }

    /// e.g. "Mon 2 Jun – Sun 8 Jun"
    static func weekRangeLabel(
        start: Date,
        end: Date,
        weekStartsOn: WeekStartDay
    ) -> String {
        let cal = calendar(weekStartsOn: weekStartsOn)
        let lastDay = cal.date(byAdding: .day, value: -1, to: end) ?? start
        let startFmt = start.formatted(.dateTime.weekday(.abbreviated).day().month(.abbreviated))
        let endFmt = lastDay.formatted(.dateTime.weekday(.abbreviated).day().month(.abbreviated))
        return "\(startFmt) – \(endFmt)"
    }

    static func daysElapsedInWeek(start: Date, now: Date = .now) -> Int {
        let cal = Calendar.current
        let elapsed = cal.dateComponents([.day], from: cal.startOfDay(for: start), to: cal.startOfDay(for: now)).day ?? 0
        return min(7, max(1, elapsed + 1))
    }
}
