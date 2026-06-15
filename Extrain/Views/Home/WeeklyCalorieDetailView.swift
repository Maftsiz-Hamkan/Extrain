//
//  WeeklyCalorieDetailView.swift
//  Extrain
//

import SwiftUI

struct WeeklyCalorieDetailView: View {
    @Environment(AppState.self) private var appState

    @State private var weekStartsOn: WeekStartDay
    @State private var days: [FoodDiaryDay] = []
    @State private var isLoading = true
    @State private var selectedDay: FoodDiaryDay?
    @State private var showWeekStartPicker = false

    init(weekStartsOn: WeekStartDay) {
        _weekStartsOn = State(initialValue: weekStartsOn)
    }

    private var weekBounds: (start: Date, end: Date) {
        WeekCalendar.weekBounds(weekStartsOn: weekStartsOn)
    }
    private var weeklyGoal: Int {
        WeekCalendar.weeklyCalorieGoal(dailyGoal: appState.profile?.dailyCalorieGoal)
    }
    private var dailyGoal: Int { appState.profile?.dailyCalorieGoal ?? 2200 }
    private var consumed: Int { days.reduce(0) { $0 + $1.totalCalories } }
    private var weekRangeLabel: String {
        WeekCalendar.weekRangeLabel(start: weekBounds.start, end: weekBounds.end, weekStartsOn: weekStartsOn)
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
        .onChange(of: weekStartsOn) { _, _ in
            Task { await load() }
        }
        .sheet(isPresented: $showWeekStartPicker) {
            WeekStartPickerSheet(selection: $weekStartsOn) { newDay in
                Task { await saveWeekStart(newDay) }
            }
            .presentationDetents([.height(530)])
            .presentationCornerRadius(24)
        }
    }

    // MARK: - Summary card

    private var summaryCard: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack {
                Text(weekRangeLabel)
                    .font(.caption)
                    .foregroundStyle(ExTrainTheme.textSecondary)
                Spacer()
                Button {
                    Haptics.tap()
                    showWeekStartPicker = true
                } label: {
                    HStack(spacing: 4) {
                        Text(weekStartsOn.label)
                            .font(.caption.weight(.semibold))
                        Image(systemName: "chevron.up.chevron.down")
                            .font(.caption2)
                    }
                    .foregroundStyle(ExTrainTheme.accent)
                }
                .buttonStyle(.plain)
            }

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

    // MARK: - Actions

    private func load() async {
        isLoading = true
        defer { isLoading = false }
        days = await appState.supabase.fetchFoodDiaryDays(from: weekBounds.start, to: weekBounds.end)
    }

    private func saveWeekStart(_ day: WeekStartDay) async {
        await ProfileFieldSaver.save(appState: appState, patch: ProfilePatch(weekStartDay: day))
    }
}

// MARK: - Week start picker sheet

private struct WeekStartPickerSheet: View {
    @Environment(\.dismiss) private var dismiss
    @Binding var selection: WeekStartDay
    var onSave: (WeekStartDay) -> Void

    var body: some View {
        NavigationStack {
            VStack(alignment: .leading, spacing: 10) {
                Text("Weekly calorie totals on the Home screen reset on this day.")
                    .font(.subheadline)
                    .foregroundStyle(ExTrainTheme.textSecondary)
                    .padding(.bottom, 4)

                ForEach(WeekStartDay.allCases) { day in
                    Button {
                        selection = day
                        onSave(day)
                        Haptics.selection()
                        dismiss()
                    } label: {
                        HStack(spacing: 12) {
                            Text(day.label)
                                .font(.subheadline)
                                .foregroundStyle(selection == day ? ExTrainTheme.accent : ExTrainTheme.textPrimary)
                            Spacer()
                            Image(systemName: selection == day ? "checkmark.circle.fill" : "circle")
                                .foregroundStyle(selection == day ? ExTrainTheme.accent : ExTrainTheme.textTertiary)
                        }
                        .padding(.vertical, 4)
                    }
                    .buttonStyle(.plain)

                    if day != WeekStartDay.allCases.last {
                        Divider().overlay(ExTrainTheme.separator)
                    }
                }

                Spacer()
            }
            .padding(ExTrainTheme.screenPadding)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            .background(ExTrainTheme.background)
            .navigationTitle("Week Starts On")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Close") { dismiss() }
                        .tint(ExTrainTheme.accent)
                }
            }
        }
    }
}
