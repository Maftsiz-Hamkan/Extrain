//
//  NutritionDayLabels.swift
//  Extrain
//

import Foundation

enum NutritionDayLabels {
    static func relativeTitle(for date: Date, calendar: Calendar = .current) -> String {
        if calendar.isDateInToday(date) { return "Today" }
        if calendar.isDateInYesterday(date) { return "Yesterday" }
        return date.formatted(.dateTime.weekday(.wide))
    }

    static func subtitle(for date: Date) -> String {
        date.formatted(.dateTime.weekday(.wide).month().day())
    }

    static func diaryTitle(for date: Date, calendar: Calendar = .current) -> String {
        if calendar.isDateInToday(date) { return "Today" }
        if calendar.isDateInYesterday(date) { return "Yesterday" }
        return date.formatted(.dateTime.weekday(.abbreviated).month(.abbreviated).day())
    }

    static func diarySubtitle(for date: Date, entryCount: Int) -> String {
        let items = entryCount == 1 ? "1 item" : "\(entryCount) items"
        return "\(date.formatted(.dateTime.month(.wide).day().year())) · \(items)"
    }
}
