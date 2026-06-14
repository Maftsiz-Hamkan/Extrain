//
//  TrainingHeatmap.swift
//  Extrain
//
//  A GitHub-style contribution grid of training days (last 17 weeks).
//

import SwiftUI

struct TrainingHeatmap: View {
    var dates: [Date]
    var weeks: Int = 17

    private let calendar = Calendar.current
    private let cell: CGFloat = 14
    private let spacing: CGFloat = 4

    private var countsByDay: [Date: Int] {
        var dict: [Date: Int] = [:]
        for date in dates {
            let day = calendar.startOfDay(for: date)
            dict[day, default: 0] += 1
        }
        return dict
    }

    /// Grid columns = weeks, rows = 7 days, anchored to the start of the current week.
    private var grid: [[Date]] {
        let today = calendar.startOfDay(for: Date())
        guard let thisWeekStart = calendar.dateInterval(of: .weekOfYear, for: today)?.start else { return [] }
        var columns: [[Date]] = []
        for week in stride(from: weeks - 1, through: 0, by: -1) {
            guard let weekStart = calendar.date(byAdding: .day, value: -week * 7, to: thisWeekStart) else { continue }
            var days: [Date] = []
            for day in 0..<7 {
                if let d = calendar.date(byAdding: .day, value: day, to: weekStart) {
                    days.append(d)
                }
            }
            columns.append(days)
        }
        return columns
    }

    var body: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(alignment: .top, spacing: spacing) {
                ForEach(grid.indices, id: \.self) { col in
                    let week = grid[col]
                    VStack(spacing: spacing) {
                        ForEach(week.indices, id: \.self) { row in
                            let day = week[row]
                            RoundedRectangle(cornerRadius: 3, style: .continuous)
                                .fill(color(for: countsByDay[day] ?? 0, isFuture: day > calendar.startOfDay(for: Date())))
                                .frame(width: cell, height: cell)
                        }
                    }
                }
            }
        }
    }

    private func color(for count: Int, isFuture: Bool) -> Color {
        if isFuture { return ExTrainTheme.surfaceElevated.opacity(0.4) }
        switch count {
        case 0: return ExTrainTheme.surfaceElevated
        case 1: return ExTrainTheme.accent.opacity(0.45)
        case 2: return ExTrainTheme.accent.opacity(0.7)
        default: return ExTrainTheme.accent
        }
    }
}
