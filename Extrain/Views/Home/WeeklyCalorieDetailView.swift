//
//  WeeklyCalorieDetailView.swift
//  Extrain
//

import SwiftUI

struct WeeklyCalorieDetailView: View {
    @Environment(AppState.self) private var appState

    let weekStart: Date
    let weekEnd: Date
    let weekStartsOn: WeekStartDay
    let weeklyGoal: Int

    @State private var days: [FoodDiaryDay] = []
    @State private var isLoading = true
    @State private var selectedDay: FoodDiaryDay?

    private var consumed: Int { days.reduce(0) { $0 + $1.totalCalories } }
    private var dailyGoal: Int { appState.profile?.dailyCalorieGoal ?? 2200 }

    private var weekRangeLabel: String {
        WeekCalendar.weekRangeLabel(start: weekStart, end: weekEnd, weekStartsOn: weekStartsOn)
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                summaryCard

                if isLoading {
                    ProgressView()
                        .tint(ExTrainTheme.accent)
                        .frame(maxWidth: .infinity)
                        .padding(.top, 24)
                } else {
                    ForEach(days) { day in
                        Button {
                            Haptics.tap()
                            selectedDay = day
                        } label: {
                            FoodDiaryDayRow(day: day)
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
            .padding(.horizontal, ExTrainTheme.screenPadding)
            .padding(.vertical, 16)
        }
        .background(ExTrainTheme.background)
        .navigationTitle("This Week")
        .navigationBarTitleDisplayMode(.large)
        .navigationDestination(item: $selectedDay) { day in
            NutritionDayDetailView(date: day.date)
                .environment(appState)
        }
        .refreshable { await load() }
        .task { await load() }
        .onChange(of: selectedDay) { _, day in
            if day == nil { Task { await load() } }
        }
    }

    private var summaryCard: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text(weekRangeLabel)
                .font(.caption)
                .foregroundStyle(ExTrainTheme.textSecondary)

            HStack(alignment: .firstTextBaseline, spacing: 6) {
                Text("\(consumed.formatted())")
                    .font(.title.weight(.bold))
                    .foregroundStyle(ExTrainTheme.accent)
                Text("/ \(weeklyGoal.formatted()) kcal")
                    .font(.subheadline.weight(.medium))
                    .foregroundStyle(ExTrainTheme.textSecondary)
            }

            ProgressBar(
                value: weeklyGoal > 0 ? Double(consumed) / Double(weeklyGoal) : 0,
                tint: consumed > weeklyGoal ? ExTrainTheme.warning : ExTrainTheme.accent
            )

            Text("Daily goal: \(dailyGoal.formatted()) kcal")
                .font(.caption)
                .foregroundStyle(ExTrainTheme.textTertiary)
        }
        .exTrainCard()
    }

    private func load() async {
        isLoading = true
        defer { isLoading = false }
        days = await appState.supabase.fetchFoodDiaryDays(from: weekStart, to: weekEnd)
    }
}
