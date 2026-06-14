//
//  WeeklyCalorieCard.swift
//  Extrain
//

import SwiftUI

struct WeeklyCalorieCard: View {
    var consumed: Int
    var weeklyGoal: Int
    var weekRangeLabel: String
    var daysElapsed: Int
    var onTap: (() -> Void)?

    private var progress: Double {
        guard weeklyGoal > 0 else { return 0 }
        return Double(consumed) / Double(weeklyGoal)
    }

    private var remaining: Int {
        max(0, weeklyGoal - consumed)
    }

    var body: some View {
        Button {
            onTap?()
        } label: {
            VStack(alignment: .leading, spacing: 14) {
                HStack(alignment: .top) {
                    VStack(alignment: .leading, spacing: 4) {
                        HStack(spacing: 6) {
                            Image(systemName: "calendar.badge.clock")
                                .font(.caption)
                                .foregroundStyle(ExTrainTheme.accent)
                            Text("WEEKLY CALORIES")
                                .font(.caption2.weight(.semibold))
                                .foregroundStyle(ExTrainTheme.textTertiary)
                        }
                        Text(weekRangeLabel)
                            .font(.caption)
                            .foregroundStyle(ExTrainTheme.textSecondary)
                    }
                    Spacer()
                    if onTap != nil {
                        Image(systemName: "chevron.right")
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(ExTrainTheme.textTertiary)
                    }
                }

                HStack(alignment: .firstTextBaseline, spacing: 6) {
                    Text("\(consumed.formatted())")
                        .font(.title.weight(.bold))
                        .foregroundStyle(ExTrainTheme.accent)
                    Text("/ \(weeklyGoal.formatted()) kcal")
                        .font(.subheadline.weight(.medium))
                        .foregroundStyle(ExTrainTheme.textSecondary)
                }

                ProgressBar(value: progress, tint: progress > 1 ? ExTrainTheme.warning : ExTrainTheme.accent)

                HStack {
                    Text("Day \(daysElapsed) of 7")
                        .font(.caption)
                        .foregroundStyle(ExTrainTheme.textTertiary)
                    Spacer()
                    Text(remaining > 0 ? "\(remaining.formatted()) kcal left" : "Goal reached")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(remaining > 0 ? ExTrainTheme.textSecondary : ExTrainTheme.accent)
                }
            }
            .exTrainCard()
        }
        .buttonStyle(.plain)
        .disabled(onTap == nil)
    }
}
