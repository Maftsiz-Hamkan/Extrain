//
//  FoodDiaryView.swift
//  Extrain
//

import SwiftUI

struct FoodDiaryView: View {
    @Environment(AppState.self) private var appState

    @State private var days: [FoodDiaryDay] = []
    @State private var isLoading = true
    @State private var selectedDay: FoodDiaryDay?

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                if isLoading {
                    ProgressView()
                        .tint(ExTrainTheme.accent)
                        .frame(maxWidth: .infinity)
                        .padding(.top, 40)
                } else if days.isEmpty {
                    EmptyStateView(
                        systemImage: "book.closed",
                        title: "No food logged yet",
                        message: "Days you log meals will appear here with your total calories."
                    )
                    .padding(.top, 20)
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
        .navigationTitle("Food Diary")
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

    private func load() async {
        isLoading = true
        defer { isLoading = false }
        days = await appState.supabase.fetchFoodDiaryDays()
    }
}

/// Shared diary row — used by Food Diary and the weekly breakdown from Home.
struct FoodDiaryDayRow: View {
    let day: FoodDiaryDay

    var body: some View {
        HStack(spacing: 14) {
            ZStack {
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .fill(ExTrainTheme.accent.opacity(0.15))
                    .frame(width: 46, height: 46)
                Image(systemName: "book.closed.fill")
                    .foregroundStyle(ExTrainTheme.accent)
            }

            VStack(alignment: .leading, spacing: 3) {
                Text(NutritionDayLabels.diaryTitle(for: day.date))
                    .font(.headline)
                    .foregroundStyle(ExTrainTheme.textPrimary)
                Text(NutritionDayLabels.diarySubtitle(for: day.date, entryCount: day.entryCount))
                    .font(.caption)
                    .foregroundStyle(ExTrainTheme.textTertiary)
            }

            Spacer()

            VStack(alignment: .trailing, spacing: 3) {
                Text("\(day.totalCalories)")
                    .font(.title3.weight(.bold))
                    .foregroundStyle(ExTrainTheme.warning)
                Text("kcal")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(ExTrainTheme.textTertiary)
            }

            Image(systemName: "chevron.right")
                .font(.caption.weight(.semibold))
                .foregroundStyle(ExTrainTheme.textTertiary)
        }
        .exTrainCard()
    }
}
